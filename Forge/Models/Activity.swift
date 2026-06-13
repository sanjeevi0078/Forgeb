import Foundation

protocol Activity: AnyObject {
    var activityDisplayName: String { get }
    var activityProgress: Double { get }  // 0–1
    func advanceProgress()
}
