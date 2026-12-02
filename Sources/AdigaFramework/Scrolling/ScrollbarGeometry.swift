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

/// The fade of a scrollbar after the content stops moving. It stays fully visible for `hold` seconds, then fades to nothing
/// over `fade` seconds. Pure, so it is tested without a timer.
public enum ScrollbarFade {
    /// Seconds the bar stays fully visible after the last activity.
    public static let hold: Double = 0.6
    /// Seconds the bar takes to fade out after `hold`.
    public static let fade: Double = 0.3

    /// The opacity, from 0 to 1, of a bar that has been idle for `idleSeconds`.
    public static func opacity(idleSeconds: Double, hold: Double = hold, fade: Double = fade) -> Double {
        guard idleSeconds > hold else { return 1 }
        return Swift.max(0, 1 - (idleSeconds - hold) / fade)
    }
}

/// The thumb arithmetic for a vertical scrollbar. Pure, so it is tested without a window.
public enum ScrollbarGeometry {
    /// The shortest thumb a scrollbar draws, in logical points, unless the track is shorter.
    public static let minimumThumbLength: Double = 24

    /// How far the content scrolls when the thumb moves `thumbDelta` points along the track. The thumb covers the
    /// viewport's share of the content, so the track it can move along is `trackLength` minus its length, and the
    /// content moves `maxScrollExtent` over that span. Zero when the content fits.
    public static func contentDelta(
        forThumbDelta thumbDelta: Double,
        trackLength: Double,
        viewportExtent: Double,
        contentExtent: Double,
        maxScrollExtent: Double,
        minThumbLength: Double = minimumThumbLength
    ) -> Double {
        guard
            let thumb = thumb(
                trackLength: trackLength, viewportExtent: viewportExtent, contentExtent: contentExtent,
                offset: 0, maxScrollExtent: maxScrollExtent, minThumbLength: minThumbLength)
        else { return 0 }
        let span = trackLength - thumb.length
        guard span > 0 else { return 0 }
        return thumbDelta * maxScrollExtent / span
    }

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
