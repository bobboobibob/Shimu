import Foundation

/// 单次定时切换尝试的结果，用于决定下一次调度时机。
nonisolated enum BeijingWallpaperScheduleOutcome: Equatable, Sendable {
    /// 已完成本时段切换（或当前外观与壁纸已满足，无需重复写入）。
    case completed
    /// 全局系统写入正忙，需要短延迟后重试。
    case busy
    /// 因值守模式暂缓执行，等待值守结束回调或进入下一时段。
    case suspended
    /// 配置或权限阻断（无图库、分组为空、未授权等），停止轮询，等待用户恢复操作后复检。
    case blocked
    /// 屏幕或文件写入临时失败，按退避策略有限次重试。
    case transientFailure
}
