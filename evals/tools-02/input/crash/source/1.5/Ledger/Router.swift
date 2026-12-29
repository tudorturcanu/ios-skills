import UIKit
import LedgerKit

/// Handles ledger:// links from widgets, shortcuts and notifications.
final class Router {
    private let store: LedgerStore
    private let tabs: UITabBarController
    private let sync: SyncService
    private let rates = RatesService()
    private var queue: [URL] = []

    init(store: LedgerStore, tabs: UITabBarController) {
        self.store = store
        self.tabs = tabs
        self.sync = SyncService(store: store)
    }

    func enqueue(_ urls: [URL]) {
        queue.append(contentsOf: urls)
        scheduleNext()
    }

    private func scheduleNext() {
        guard !queue.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard !self.queue.isEmpty else { return }
            self.open(self.queue.removeFirst())
            self.scheduleNext()
        }
    }

    func open(_ url: URL) {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var query: [String: String] = [:]
        for item in components?.queryItems ?? [] {
            query[item.name] = item.value ?? ""
        }
        let identifier = query["id"].flatMap { Int($0) }

        switch (url.host ?? "", url.lastPathComponent) {
        case ("reports", "summary"):
            reportsScreen().show(.summary)
        case ("reports", "categories"):
            reportsScreen().show(.categories)
        case ("reports", "payees"):
            reportsScreen().show(.payees)
        case ("reports", "trend"):
            reportsScreen().show(.trend(query["year"].flatMap { Int($0) } ?? 2026))
        case ("activity", "show"):
            _ = select(0, as: TransactionsViewController.self)
        case ("activity", "archived"):
            select(0, as: TransactionsViewController.self).setShowsArchived(query["show"] != "0")
        case ("activity", "restore"):
            if let identifier { store.restore(id: identifier) }
        case ("activity", "archive"):
            if let identifier { select(0, as: TransactionsViewController.self).archive(id: identifier) }
        case ("activity", "split"):
            if let identifier { split(id: identifier, people: query["people"] ?? "") }
        case ("activity", "receipt"):
            if let identifier { shareReceipt(id: identifier) }
        case ("budget", "show"):
            _ = select(2, as: BudgetViewController.self)
        case ("budget", "reset"):
            select(2, as: BudgetViewController.self).resetAllocations()
        case ("budget", "distribute"):
            let amount = query["amount"].flatMap { Int($0) } ?? 0
            select(2, as: BudgetViewController.self)
                .distribute(Money(minorUnits: amount, currency: store.homeCurrency))
        case ("categories", "show"):
            select(3, as: CategoriesViewController.self).reload()
        case ("categories", "delete"):
            if let identifier { store.removeCategory(id: identifier) }
        case ("categories", "move"):
            if let identifier { store.moveCategory(id: identifier, under: query["parent"].flatMap { Int($0) }) }
        case ("data", "import"):
            ImportService(store: store).importStatement(at: file(query["file"] ?? "statement.csv"))
        case ("data", "export"):
            tabs.present(ExportViewController(store: store), animated: false)
        case ("data", "close"):
            tabs.dismiss(animated: false)
        case ("data", "sync"):
            sync.pull(from: file(query["file"] ?? "inbox.json"))
        case ("data", "rates"):
            refreshRates(from: file(query["file"] ?? "rates.json"))
        default:
            break
        }
    }

    private func select<T: UIViewController>(_ index: Int, as type: T.Type) -> T {
        tabs.selectedIndex = index
        let navigation = tabs.viewControllers![index] as! UINavigationController
        navigation.popToRootViewController(animated: false)
        let controller = navigation.viewControllers[0] as! T
        controller.loadViewIfNeeded()
        return controller
    }

    private func reportsScreen() -> ReportsViewController {
        select(1, as: ReportsViewController.self)
    }

    private func split(id: Int, people: String) {
        guard let transaction = store.transaction(id: id) else { return }
        let list = select(0, as: TransactionsViewController.self)
        let screen = SplitViewController(transaction: transaction)
        list.navigationController?.pushViewController(screen, animated: false)
        screen.fill(people: people)
        screen.splitTapped()
    }

    private func shareReceipt(id: Int) {
        guard let transaction = store.transaction(id: id) else { return }
        let exporter = ReceiptExporter(store: store)
        exporter.write(exporter.receipt(for: transaction), name: "receipt-\(id).txt")
    }

    private func file(_ name: String) -> URL {
        LedgerStore.documentsDirectory.appendingPathComponent(name)
    }

    private func refreshRates(from url: URL) {
        let current = store.rates
        Task.detached(priority: .userInitiated) { [rates, store] in
            let updated = await rates.refresh(from: url, into: current)
            await MainActor.run { store.rates = updated }
        }
    }
}
