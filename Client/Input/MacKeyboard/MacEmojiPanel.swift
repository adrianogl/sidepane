import UIKit

final class MacEmojiPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    var onEmoji: ((Character) -> Void)?
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            let size = MacKeyboardConstants.emojiCellSize * scale
            layout.itemSize = CGSize(width: size, height: size)
            collection.reloadData()
        }
    }
    private let layout = UICollectionViewFlowLayout()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let emojis: [Character] = MacKeyboardConstants.emojiRanges.flatMap { range in
        range.compactMap(Unicode.Scalar.init).filter(\.properties.isEmojiPresentation).map { Character($0) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(MacKeyboardConstants.keyboardBackground)
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.itemSize = CGSize(width: MacKeyboardConstants.emojiCellSize, height: MacKeyboardConstants.emojiCellSize)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.dataSource = self
        collection.delegate = self
        collection.register(MacEmojiCell.self, forCellWithReuseIdentifier: MacEmojiCell.reuseIdentifier)
        addSubview(collection)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        collection.frame = bounds
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        emojis.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: MacEmojiCell.reuseIdentifier, for: indexPath)
        (cell as? MacEmojiCell)?.show(emojis[indexPath.item], fontSize: MacKeyboardConstants.emojiFontSize * scale)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        onEmoji?(emojis[indexPath.item])
    }
}
