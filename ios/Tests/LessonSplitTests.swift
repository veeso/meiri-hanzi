import CoreGraphics
@testable import Meiri_Hanzi
import Testing

struct LessonSplitTests {
    @Test(arguments: [
        (CGSize(width: 951, height: 669), true), // Duo inner display, landscape
        (CGSize(width: 669, height: 951), false), // Duo inner display, portrait
        (CGSize(width: 956, height: 440), false), // Pro Max in landscape
        (CGSize(width: 440, height: 956), false), // Pro Max in portrait
        (CGSize(width: 501, height: 500), true), // short edge at the limit
        (CGSize(width: 1000, height: 499), false), // short edge just under
        (CGSize(width: 500, height: 500), false), // square is not landscape
        (CGSize.zero, false), // before first layout
    ])
    func splitsOnlyWideLandscapeAreas(size: CGSize, split: Bool) {
        #expect(LessonView.isSplit(size) == split)
    }
}
