import UIKit
import Combine

final class GridViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    var onSelect: ((Photo) -> Void)?
    var onClose: (() -> Void)?

    private let viewModel: GridViewModel
    private let images: ImagePipeline
    private var bag = Set<AnyCancellable>()
    private lazy var collection: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.itemSize = CGSize(width: 122, height: 122)
        layout.minimumInteritemSpacing = 2
        layout.minimumLineSpacing = 2
        return UICollectionView(frame: .zero, collectionViewLayout: layout)
    }()

    init(viewModel: GridViewModel, images: ImagePipeline) {
        self.viewModel = viewModel
        self.images = images
        super.init(nibName: nil, bundle: nil)
        title = viewModel.album.name
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        collection.frame = view.bounds
        collection.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collection.register(PhotoThumbnailCell.self,
                            forCellWithReuseIdentifier: PhotoThumbnailCell.reuseIdentifier)
        collection.dataSource = self
        collection.delegate = self
        view.addSubview(collection)

        viewModel.$favoriteIDs
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.collection.reloadData()
                }
            }
            .store(in: &bag)

        viewModel.$headline
            .sink { [unowned self] text in
                navigationItem.prompt = text
            }
            .store(in: &bag)

        viewModel.warmUp()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent {
            viewModel.stop()
            onClose?()
        }
    }

    func toggleFavorite(at index: Int) {
        viewModel.toggleFavorite(at: index)
    }

    func openPhoto(at index: Int) {
        guard viewModel.photos.indices.contains(index) else { return }
        onSelect?(viewModel.photos[index])
    }

    func goBack() {
        navigationController?.popViewController(animated: false)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        viewModel.photos.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoThumbnailCell.reuseIdentifier,
                                                      for: indexPath)
        let photo = viewModel.photos[indexPath.item]
        (cell as? PhotoThumbnailCell)?.configure(image: images.thumbnail(for: photo),
                                                 isFavorite: viewModel.favoriteIDs.contains(photo.id))
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        openPhoto(at: indexPath.item)
    }
}
