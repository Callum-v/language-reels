import SwiftUI

/// A reel's picture with its own text out of sight: the part without text fills the place, and dark edges hide what is left.
struct CoveredReel<Picture: View>: View {
    let cover: TextCover
    /// Height of the picture for its width.
    var shape = 16.0 / 9
    @ViewBuilder let picture: Picture

    var body: some View {
        GeometryReader { place in
            let window = cover.window
            // Fills the place: on another phone a little more is cut, never less.
            let width = max(place.size.width / window.width, place.size.height / (window.height * shape))
            let height = width * shape
            let top = place.size.height / 2 - window.midY * height
            ZStack(alignment: .topLeading) {
                picture.frame(width: width, height: height).offset(x: place.size.width / 2 - window.midX * width, y: top)
                ForEach(cover.covers, id: \.minY) { edge in
                    let above = edge.midY < window.midY
                    let inner = top + (above ? edge.maxY : edge.minY) * height
                    band(height: max(0, above ? inner : place.size.height - inner), above: above)
                        .offset(y: above ? 0 : inner - fade)
                }
            }
            .frame(width: place.size.width, height: place.size.height, alignment: .topLeading)
            .clipped()
        }
        .background(Theme.bg)
    }

    private let fade: CGFloat = 28

    /// Solid over the text, then fading into the picture.
    private func band(height: CGFloat, above: Bool) -> some View {
        VStack(spacing: 0) {
            if above { Theme.bg.frame(height: height) }
            LinearGradient(colors: [Theme.bg, Theme.bg.opacity(0)], startPoint: above ? .top : .bottom, endPoint: above ? .bottom : .top)
                .frame(height: fade)
            if !above { Theme.bg.frame(height: height) }
        }
    }
}
