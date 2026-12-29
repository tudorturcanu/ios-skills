import UIKit

final class CommentsViewController: UIViewController, UITableViewDataSource {
    private let viewModel: CommentsViewModel
    private let themes: ThemeManager
    private let header = UILabel()
    private let table = UITableView()
    private let field = UITextField()
    private var textColor = UIColor.label
    private var themeToken: NSObjectProtocol?

    init(viewModel: CommentsViewModel, themes: ThemeManager) {
        self.viewModel = viewModel
        self.themes = themes
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let width = view.bounds.width

        header.frame = CGRect(x: 16, y: 60, width: width - 32, height: 30)
        header.font = .preferredFont(forTextStyle: .headline)
        view.addSubview(header)

        table.frame = CGRect(x: 0, y: 100, width: width, height: view.bounds.height - 170)
        table.dataSource = self
        view.addSubview(table)

        field.frame = CGRect(x: 16, y: view.bounds.height - 62, width: width - 32, height: 38)
        field.borderStyle = .roundedRect
        field.placeholder = "Add a comment"
        field.addAction(UIAction { [weak self] _ in
            self?.submit()
        }, for: .editingDidEndOnExit)
        view.addSubview(field)

        viewModel.onChange = { [weak self] in
            self?.reload()
        }

        themeToken = themes.observe { theme in
            self.apply(theme)
        }

        viewModel.load()
    }

    deinit {
        if let themeToken {
            themes.stopObserving(themeToken)
        }
    }

    private func apply(_ theme: Theme) {
        view.backgroundColor = theme.background
        table.backgroundColor = theme.background
        header.textColor = theme.text
        textColor = theme.text
        table.reloadData()
    }

    private func reload() {
        header.text = viewModel.title
        table.reloadData()
    }

    private func submit() {
        viewModel.post(field.text ?? "")
        field.text = nil
    }

    func close() {
        presentingViewController?.dismiss(animated: false)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.comments.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "comment")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "comment")
        let comment = viewModel.comments[indexPath.row]
        cell.textLabel?.text = comment.body
        cell.textLabel?.textColor = textColor
        cell.detailTextLabel?.text = comment.author
        cell.backgroundColor = .clear
        return cell
    }
}
