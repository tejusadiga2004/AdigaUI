/// Where a scrollbar's thumb sits on its track, in logical points from the track's start.
public struct ScrollbarThumb: Hashable, Sendable {
    /// Distance from the start of the track to the thumb's leading edge.
    public var start: Double
    /// Length of the thumb along the track.
    public var length: Double

    public init(start: Double, length: Double) {
        self.start = start
        self.length = length
    }
}

/// The thumb arithmetic for a vertical scrollbar. Pure, so it is tested without a window.
public enum ScrollbarGeometry {
    /// The thumb for a track of `trackLength`, or `nil` when the content fits the viewport (no thumb is shown).
    ///
    /// The thumb is as long as the visible share of the content, but never shorter than `minThumbLength` (or the
    /// track, when that is shorter). Its position follows the scroll offset across the free track space.
    public static func thumb(
        trackLength: Double,
        viewportExtent: Double,
        contentExtent: Double,
        offset: Double,
        maxScrollExtent: Double,
        minThumbLength: Double
    ) -> ScrollbarThumb? {
        guard trackLength > 0, viewportExtent > 0, contentExtent > viewportExtent else {
            return nil
        }
        let proportional = trackLength * viewportExtent / contentExtent
        let length = Swift.min(trackLength, Swift.max(proportional, Swift.min(minThumbLength, trackLength)))
        let fraction = maxScrollExtent > 0 ? Swift.min(Swift.max(offset / maxScrollExtent, 0), 1) : 0
        return ScrollbarThumb(start: (trackLength - length) * fraction, length: length)
    }
}
