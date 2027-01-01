import Foundation

@main enum DetectionTests {
    static func main() {
        let yes = ["直播已结束","本场直播已结束","該直播已結束","主播已下播啦","直播间已关闭","直播已结束，感谢观看","已下播","主播已下播，去看回放"]
        for title in yes {
            precondition(Signals.evaluate([ReadLine(title, y: 0.025)]) == .heading, title)
        }
        for title in ["直播已结束？","主播已下播吗","直播中","马上下播","直播已暂停","网络异常","提前预约","开播通知我","关闭直播","测试：直播已结束"] {
            precondition(!Signals.evaluate([ReadLine(title)]).ended, title)
        }
        precondition(!Signals.evaluate([ReadLine("直播已结束", x: 0.15, y: 0.65)]).ended)
        let view = ReadLine("5.4万人看过", x: 0.34, y: 0.22)
        let bell = ReadLine("开播通知我", x: 0.82, y: 0.35)
        let invite = ReadLine("提前预约，锁定下场精彩直播", x: 0.35, y: 0.29)
        precondition(Signals.evaluate([view, bell, invite]) == .summary)
        precondition(!Signals.evaluate([view, bell]).ended)
        precondition(!Signals.evaluate([invite, bell]).ended)
        precondition(Signals.evaluate([]) == .noText)
        var detector = Confirmation()
        precondition(!detector.ingest(.heading, at: 0))
        precondition(!detector.ingest(.otherText, at: 1))
        precondition(!detector.ingest(.summary, at: 2))
        precondition(!detector.ingest(.heading, at: 12))
        precondition(!detector.ingest(.heading, at: 12.3))
        precondition(detector.ingest(.heading, at: 13.2))
        precondition(!detector.ingest(.heading, at: 14.3))
        precondition(Door.link(in: "复制到抖音 https://v.douyin.com/aaa_123/，一起来看直播")?.host == "v.douyin.com")
        precondition(Door.link(in: "https://douyin.com.invalid/") == nil)
        precondition(Door.link(in: "https://example.org@douyin.com/") == nil)
        print("DingBo detection and URL checks passed")
    }
}
