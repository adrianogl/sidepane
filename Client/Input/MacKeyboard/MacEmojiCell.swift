import UIKit

final class MacEmojiCell: UICollectionViewCell {
    static let reuseIdentifier = "MacEmojiCell"
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        contentView.addSubview(label)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds
    }

    func show(_ emoji: Character, fontSize: CGFloat) {
        label.text = String(emoji)
        label.font = .systemFont(ofSize: fontSize)
    }
}
