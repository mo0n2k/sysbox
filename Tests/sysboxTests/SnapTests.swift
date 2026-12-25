import CoreGraphics
import Testing
@testable import sysbox

@Suite struct SnapSpotTests {
    let size = CGSize(width: 200, height: 300)
    let main = CGRect(x: 0, y: 50, width: 1400, height: 850)
    let second = CGRect(x: -1920, y: 400, width: 1920, height: 1000)

    @Test func everySpotKeepsOneMargin() {
        let expected: [SnapSpot: CGPoint] = [
            .topLeft: CGPoint(x: 24, y: 576), .top: CGPoint(x: 600, y: 576), .topRight: CGPoint(x: 1176, y: 576),
            .left: CGPoint(x: 24, y: 325), .right: CGPoint(x: 1176, y: 325),
            .bottomLeft: CGPoint(x: 24, y: 74), .bottom: CGPoint(x: 600, y: 74), .bottomRight: CGPoint(x: 1176, y: 74),
        ]
        for spot in SnapSpot.allCases {
            #expect(spot.origin(size: size, screen: main) == expected[spot])
        }
    }

    @Test(arguments: SnapSpot.allCases) func dropsNearASpotSnapToIt(spot: SnapSpot) {
        for screen in [main, second] {
            let origin = spot.origin(size: size, screen: screen)
            let dropped = CGRect(origin: CGPoint(x: origin.x + 60, y: origin.y - 50), size: size)
            #expect(SnapSpot.nearest(to: dropped, screen: screen) == spot)
        }
    }

    @Test func cornersHoldWhenTheHeightChanges() {
        let taller = CGSize(width: 200, height: 500)
        #expect(SnapSpot.topRight.origin(size: taller, screen: main).y + 500 == 876)
        #expect(SnapSpot.bottomRight.origin(size: taller, screen: main).y == 74)
    }

    @Test func panelLargerThanTheSpaceKeepsItsTopLeftVisible() {
        let huge = CGSize(width: 2000, height: 1200)
        for spot in SnapSpot.allCases {
            #expect(spot.origin(size: huge, screen: main) == CGPoint(x: 24, y: 876 - 1200))
        }
    }

    @Test func screenIsTheOneShowingMostOfThePanel() {
        let across = CGRect(x: -150, y: 500, width: 200, height: 300)
        #expect(PanelPlacement.screen(for: across, screens: [main, second]) == second)
        let nowhere = CGRect(x: 5000, y: 500, width: 200, height: 300)
        #expect(PanelPlacement.screen(for: nowhere, screens: [second, main]) == main)
        #expect(PanelPlacement.screen(for: across, screens: []) == nil)
    }
}

@MainActor
@Test func onlyAWindowAroundTheWholePanelCoversIt() {
    let panel = CGRect(x: 24, y: 226, width: 496, height: 823)
    #expect(CoverCheck.isInsideAWindow(panel, windows: [CGRect(x: 0, y: 0, width: 1710, height: 1073)]))
    #expect(!CoverCheck.isInsideAWindow(panel, windows: [CGRect(x: 0, y: 0, width: 1710, height: 1040)]))
    #expect(!CoverCheck.isInsideAWindow(panel, windows: [
        CGRect(x: 0, y: 0, width: 300, height: 1073), CGRect(x: 300, y: 0, width: 300, height: 1073),
    ]))
    #expect(!CoverCheck.isInsideAWindow(panel, windows: []))
    #expect(panel.contains(CoverCheck.probeFrame(in: panel)))
}
