import UIKit
import Combine

final class SearchViewController: UIViewController, UITableViewDataSource {
    var onClose: (() -> Void)?

    private let viewModel: SearchViewModel
    private let field = UITextField()
    private let summaryLabel = UILabel()
    private let table = UITableView()
    private var results: [Photo] = []
    private var bag = Set<AnyCancellable>()

    init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let width = view.bounds.width

        field.frame = CGRect(x: 16, y: 70, width: width - 32, height: 40)
        field.borderStyle = .roundedRect
        field.placeholder = "Search photos"
        field.addAction(UIAction { [unowned self] _ in
            viewModel.query = field.text ?? ""
        }, for: .editingChanged)
        view.addSubview(field)

        summaryLabel.frame = CGRect(x: 16, y: 118, width: width - 32, height: 20)
        view.addSubview(summaryLabel)

        table.frame = CGRect(x: 0, y: 146, width: width, height: view.bounds.height - 146)
        table.dataSource = self
        view.addSubview(table)

        viewModel.$results
            .sink { [weak self] photos in
                self?.results = photos
                self?.table.reloadData()
            }
            .store(in: &bag)

        viewModel.$summary
            .sink { [weak self] text in
                self?.summaryLabel.text = text
            }
            .store(in: &bag)
    }

    func enter(query: String) {
        field.text = query
        viewModel.query = query
    }

    func close() {
        onClose?()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        results.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "result")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "result")
        cell.textLabel?.text = results[indexPath.row].title
        cell.detailTextLabel?.text = results[indexPath.row].subtitle
        return cell
    }
}
