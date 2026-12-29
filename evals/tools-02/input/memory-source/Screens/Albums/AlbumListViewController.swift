import UIKit

final class AlbumListViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onSelectAlbum: ((Album) -> Void)?
    var onSearch: (() -> Void)?

    private let viewModel: AlbumListViewModel
    private let themes: ThemeManager
    private let table = UITableView(frame: .zero, style: .insetGrouped)
    private var themeToken: NSObjectProtocol?

    init(viewModel: AlbumListViewModel, themes: ThemeManager) {
        self.viewModel = viewModel
        self.themes = themes
        super.init(nibName: nil, bundle: nil)
        title = "Albums"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        table.frame = view.bounds
        table.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        table.register(AlbumCell.self, forCellReuseIdentifier: AlbumCell.reuseIdentifier)
        table.dataSource = self
        table.delegate = self
        view.addSubview(table)

        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .search, primaryAction: UIAction { [weak self] _ in
            self?.openSearch()
        })

        themeToken = themes.observe { [weak self] theme in
            self?.view.backgroundColor = theme.background
            self?.table.backgroundColor = theme.background
            self?.table.reloadData()
        }
    }

    deinit {
        if let themeToken {
            themes.stopObserving(themeToken)
        }
    }

    func openSearch() {
        onSearch?()
    }

    func openAlbum(at index: Int) {
        guard viewModel.albums.indices.contains(index) else { return }
        onSelectAlbum?(viewModel.albums[index])
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.albums.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: AlbumCell.reuseIdentifier, for: indexPath)
        (cell as? AlbumCell)?.configure(with: viewModel.albums[indexPath.row], theme: themes.current)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        openAlbum(at: indexPath.row)
    }
}
