#!/usr/bin/env python3
"""Evaluate URLs against a local apple-app-site-association file and lint its rules.

Implements Apple's documented applinks matching. Read-only, standard library, no network.
On a Mac, `sudo swcutil verify -d DOMAIN -j FILE -u URL` is the system's own check.
"""
import argparse
import json
import re
import string
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit

# Locale.LanguageCode.isoLanguageCodes and two-letter Locale.Region.isoRegions (macOS 27).
LANGUAGES = """aa ab ace acf ach ada ady ae aeb af afh agq ain ak akk akz ale aln alt am an ang anp apw ar arc arn aro arp arq ars arw ary arz as asa ase ast av avk awa ay az ba bal ban bar bas bax bbc bbj be bej bem ber bew bez bfd bfq bg bgc bgn bho bi bik bin bjn bkm bla blo bm bn bo bpy bqi br bra brh brx bs bss bua bug bum byn byv ca cad car cay cch ccp ce ceb cgg ch chb chg chk chm chn cho chp chr chy cic ckb co com cop cps cr crh crj crk crl crm cs csb cst csw cu cv cwd cy da dak dar dav de del den dgr din dje doi dsb dtp dua dum dv dyo dyu dz dzg ebu ee efi egl egy eka el elx en enm eo es esu et eu ewo ext fa fan fat ff fi fil fit fj fla fo fon fr frc frm fro frp frr frs fur fy ga gaa gag gan gay gba gbz gcf gd gez gil gl glk gmh gn goh gom gon gor got grb grc gsw gu guc gur guz gv gwi ha hai hak haw hch he hi hif hil hit hmn ho hr hsb hsn ht hu hup hy hz ia iba ibb id ie ig ii ik ilo inh io is isc it iu izh ja jam jbo jgo jmc jpr jrb jut jv ka kaa kab kac kaj kam kaw kbd kbl kcg kde kea ken kfo kg kgp kha kho khq khw ki kio kiu kj kk kkj kl kln km kmb kn ko koi kok kos kpe kr krc kri krj krl kru ks ksb ksf ksh ku kum kut kv kw kxv ky la lad lag lah lam lb lez lfn lg li lij liv lkt lmo ln lo lol loz lrc lt ltg lu lua lui lun luo lus lut luy lv lzh lzz mad maf mag mai mak man mas mde mdf mdh mdr men mer mfe mg mga mgh mgo mh mi mic mid min mis mk ml mn mnc mni moh mos mr mrj ms mt mua mul mus mwl mwr mwv my mye myv mzn na nan nap naq nb nd nds ne new nez ng nia niu njo nl nmg nn nnh nnp no nog non nov nqo nr nso nus nv nwc ny nym nyn nyo nzi oc oj om or os osa ota otk oui pa pag pal pam pap pau pcd pcm pdc pdt peo pfl phn pi pl pms pnt pon pqm prg pro ps pt qu quc qug raj rap rar rej rgn rhg rif rm rn ro rof rom rtm ru rue rug rup rw rwk sa sad sah sam saq sas sat saz sba sbp sc scn sco sd sdc sdh se see seh sei sel ses sg sga sgs shi shn shp shu si sid sjd sje sju sk sl sli sly sm sma smj smn sms sn snk so sog sq sr srn srr srs ss ssy st stq su suk sus sux sv sw swb syc syr szl ta tcy te tem teo ter tet tg th ti tig tiv tk tkl tkr tlh tli tly tmh tn to tog tok tpi tr tru trv ts tsd tsi tt ttt tum tvl tw twq ty tyv tzm udm ug uga uk umb und ur uz vai ve vec vep vi vls vmf vmw vo vot vro vun wa wae wal war was wbp wo wuu xal xh xmf xnr xog yao yap yav ybb yi yo yrl yue za zap zbl zea zen zgh zh zu zun zxx zza""".split()
REGIONS = """AC AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CP CQ CR CU CV CW CX CY CZ DE DG DJ DK DM DO DZ EA EC EE EG EH ER ES ET EU EZ FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU IC ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA QO RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TA TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM UN US UY UZ VA VC VE VG VI VN VU WF WS XK YE YT ZA ZM ZW""".split()
PREDEFINED = {
    'alpha': list(string.ascii_letters), 'upper': list(string.ascii_uppercase),
    'lower': list(string.ascii_lowercase), 'alnum': list(string.ascii_letters + string.digits),
    'digit': list(string.digits), 'xdigit': list(string.hexdigits),
    'lang': LANGUAGES, 'region': REGIONS,
}
VARIABLE = re.compile(r'\$\(([^()$]*)\)')


def wildcard(text):
    return ''.join('.*' if c == '*' else '.' if c == '?' else re.escape(c) for c in text)


def compile_pattern(pattern, variables, case_sensitive, warnings):
    out, position = [], 0
    for match in VARIABLE.finditer(pattern):
        out.append(wildcard(pattern[position:match.start()]))
        name = match.group(1)
        if name in variables:
            values = variables[name]
        elif name in PREDEFINED:
            values = PREDEFINED[name]
        else:
            warnings.add(f'Undefined substitution variable $({name}) in pattern {pattern!r}')
            values = []
        out.append('(?:%s)' % '|'.join(wildcard(v) for v in sorted(values, key=len, reverse=True))
                   if values else '(?!)')
        position = match.end()
    out.append(wildcard(pattern[position:]))
    return re.compile(''.join(out), 0 if case_sensitive else re.IGNORECASE)


def matches(pattern, value, variables, options, warnings):
    return compile_pattern(pattern, variables, options['caseSensitive'], warnings).fullmatch(value) is not None


def query_items(query):
    items = []
    for part in query.split('&'):
        if part:
            name, _, value = part.partition('=')
            items.append((name, value))
    return items


def component_matches(component, url, variables, options, warnings):
    path, query, fragment = url.path or '/', url.query, url.fragment
    if not options['percentEncoded']:
        path, query, fragment = unquote(path), unquote(query), unquote(fragment)
    if not matches(component.get('/', '*'), path, variables, options, warnings):
        return False
    if not matches(component.get('#', '*'), fragment, variables, options, warnings):
        return False
    wanted = component.get('?', '*')
    if isinstance(wanted, str):
        return matches(wanted, query, variables, options, warnings)
    items = query_items(query)
    fold = (lambda s: s) if options['caseSensitive'] else str.lower
    for name, pattern in wanted.items():
        # A missing item is matched as an empty string; every repeat of a name must match.
        values = [v for n, v in items if fold(n) == fold(name)] or ['']
        if not all(matches(pattern, v, variables, options, warnings) for v in values):
            return False
    return True


def legacy_match(paths, url, variables, options, warnings):
    path = url.path or '/'
    for index, raw in enumerate(paths):
        excluded = raw.startswith('NOT ')
        if matches(raw[4:] if excluded else raw, path, variables, options, warnings):
            return index, excluded
    return None


def rules(aasa):
    applinks = aasa.get('applinks')
    if not isinstance(applinks, dict) or not isinstance(applinks.get('details'), list):
        raise ValueError('Expected applinks.details array')
    variables = applinks.get('substitutionVariables', {})
    for index, detail in enumerate(applinks['details']):
        if not isinstance(detail, dict):
            raise ValueError(f'details[{index}] must be an object')
        apps = detail.get('appIDs') or ([detail['appID']] if 'appID' in detail else [])
        options = {'caseSensitive': True, 'percentEncoded': True}
        for source in (applinks.get('defaults', {}), detail.get('defaults', {})):
            options.update({k: v for k, v in source.items() if k in options})
        yield index, apps, detail, options, variables


def evaluate(aasa, url, warnings):
    parts = urlsplit(url)
    blocked = []
    for index, apps, detail, options, variables in rules(aasa):
        verdict = None
        if 'components' in detail:
            for number, component in enumerate(detail['components']):
                local = dict(options)
                local.update({k: component[k] for k in local if k in component})
                if component_matches(component, parts, variables, local, warnings):
                    verdict = (f'details[{index}].components[{number}]', component.get('exclude', False))
                    break
        else:
            found = legacy_match(detail.get('paths', []), parts, variables, options, warnings)
            if found:
                verdict = (f'details[{index}].paths[{found[0]}]', found[1])
        if not verdict:
            continue
        rule, excluded = verdict
        if excluded:
            blocked.append(rule)
            continue
        result = {'url': url, 'opens': apps[0] if apps else None, 'rule': rule}
        if len(apps) > 1:
            result['also_listed'] = apps[1:]
        if blocked:
            result['verify'] = ('An earlier entry excluded this URL and a later entry matched it; '
                                'Apple does not document this case. Check with swcutil.')
            result['excluded_by'] = blocked
        return result
    result = {'url': url, 'opens': None}
    if blocked:
        result['excluded_by'] = blocked
    return result


def order_warnings(aasa, warnings):
    """Warn about path rules that an earlier, broader rule makes unreachable, and unencoded patterns."""
    earlier = []
    for index, apps, detail, options, variables in rules(aasa):
        for number, component in enumerate(detail.get('components', [])):
            where = f'details[{index}].components[{number}]'
            path = component.get('/', '*')
            encoded = component.get('percentEncoded', options['percentEncoded'])
            if encoded and any(ord(c) > 126 or c == ' ' for c in path):
                warnings.add(f'{where}: "{path}" has unencoded characters and will not match encoded URLs; '
                             'percent-encode them or set "percentEncoded": false')
            for other_where, other_pattern, other_excludes in earlier:
                if other_pattern.fullmatch(path):
                    effect = 'exclusion' if component.get('exclude') else 'rule'
                    warnings.add(f'{where} ({effect} "{path}") never applies: {other_where} comes first and covers it')
                    break
            if not {'?', '#'} & set(component):
                sensitive = component.get('caseSensitive', options['caseSensitive'])
                earlier.append((where, compile_pattern(path, variables, sensitive, warnings), component.get('exclude', False)))


def lint(aasa):
    warnings = set()
    applinks = aasa.get('applinks', {})
    for name, values in applinks.get('substitutionVariables', {}).items():
        if any(c in name for c in '$()'):
            warnings.add(f'Substitution variable name {name!r} may not contain $ ( )')
        for value in values:
            if '$(' in value:
                warnings.add(f'$({name}) value {value!r} references another variable, which is not supported')
    for index, apps, detail, options, variables in rules(aasa):
        if not apps:
            warnings.add(f'details[{index}] has no appIDs')
        if 'paths' in detail and 'components' in detail:
            warnings.add(f'details[{index}] mixes legacy paths with components; do not mix formats')
        catch_all, shadowed = None, []
        for number, component in enumerate(detail.get('components', [])):
            where = f'details[{index}].components[{number}]'
            unknown = set(component) - {'/', '?', '#', 'exclude', 'comment', 'caseSensitive', 'percentEncoded'}
            if unknown:
                warnings.add(f'{where} has unknown keys {sorted(unknown)}')
            if catch_all:
                shadowed.append(number)
                continue
            query = component.get('?', '*')
            any_query = query == '*' or (isinstance(query, dict) and all(v == '*' for v in query.values()))
            if component.get('/', '*') in ('*', '/*') and component.get('#', '*') == '*' and any_query:
                catch_all = where
                if component.get('exclude'):
                    warnings.add(f'{where} EXCLUDES EVERY URL: "*" also matches a missing query item '
                                 '(treated as empty). Use "?*" to require a value.')
            elif component.get('exclude') and isinstance(query, dict) and any(v == '*' for v in query.values()):
                warnings.add(f'{where}: query value "*" also matches URLs without that item, so it excludes '
                             'more than it looks. Use "?*" to require a value.')
            for pattern in [component.get('/', '*'), component.get('#', '*')]:
                compile_pattern(pattern, variables, True, warnings)
        if shadowed:
            warnings.add(f'details[{index}].components {shadowed} are unreachable: {catch_all} matches every URL')
    order_warnings(aasa, warnings)
    return sorted(warnings)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('aasa', type=Path)
    parser.add_argument('--url', action='append', default=[])
    parser.add_argument('--urls-file', type=Path, help='One URL per line')
    args = parser.parse_args()
    try:
        aasa = json.loads(args.aasa.read_text())
        urls = list(args.url)
        if args.urls_file:
            urls += [u.strip() for u in args.urls_file.read_text().splitlines() if u.strip()]
        warnings = set(lint(aasa))
        results = [evaluate(aasa, url, warnings) for url in urls]
    except (OSError, ValueError, TypeError, AttributeError, RecursionError, re.error) as exc:
        print(json.dumps({'error': str(exc)}), file=sys.stderr)
        return 2
    print(json.dumps({'warnings': sorted(warnings), 'results': results}, indent=2))
    return 0


if __name__ == '__main__':
    sys.exit(main())
