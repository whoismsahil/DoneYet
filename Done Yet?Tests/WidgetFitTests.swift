import CoreGraphics
import Testing

@testable import Done_Yet_

struct WidgetFitTests {
    @Test func iPhoneShapedCanvasIsUnchanged() {
        let fit = WidgetFit(reference: WidgetFit.largeReference, canvas: WidgetFit.largeReference)
        #expect(fit == .identity)
    }

    /// iPadOS widget canvases, from Apple's widget specifications.
    @Test(arguments: [CGSize(width: 305.5, height: 305.5), CGSize(width: 342, height: 342), CGSize(width: 378.5, height: 378.5)])
    func largeCircleAndPetStayPlacedFromTheBottomRight(canvas: CGSize) {
        let fit = WidgetFit(reference: WidgetFit.largeReference, canvas: canvas)
        let center = fit.point(x: 278, y: 304)
        #expect(abs((canvas.width - center.x) - 86 * fit.scale) < 0.01)
        #expect(abs((canvas.height - center.y) - 78 * fit.scale) < 0.01)
        let petBottom = fit.point(x: 0, y: WidgetLayout.petTopLarge + WidgetLayout.petHeight * WidgetLayout.petScaleLarge).y
        #expect(petBottom <= canvas.height)
    }

    @Test func listRowsNeverExceedTheRoomAvailable() {
        #expect(WidgetFit.listRows(total: 3, cap: 7, available: 90, rowHeight: 30, moreHeight: 18) == 3)
        #expect(WidgetFit.listRows(total: 10, cap: 7, available: 90, rowHeight: 30, moreHeight: 18) == 2)
        #expect(WidgetFit.listRows(total: 10, cap: 7, available: 500, rowHeight: 30, moreHeight: 18) == 7)
    }
}
