import Foundation
@preconcurrency import WatchConnectivity

private actor WatchSyncReceiverProxy {
    private var receiver: (@Sendable (HabitSyncPayload) async -> Void)?
    private var pending: [HabitSyncPayload] = []

    func setReceiver(_ receiver: @escaping @Sendable (HabitSyncPayload) async -> Void) async {
        self.receiver = receiver

        guard !pending.isEmpty else { return }
        let bufferedPayloads = pending
        pending.removeAll()

        for payload in bufferedPayloads {
            await receiver(payload)
        }
    }

    func deliver(_ payload: HabitSyncPayload) async {
        guard let receiver else {
            pending.append(payload)
            return
        }

        await receiver(payload)
    }
}

public final class WatchSyncManager: NSObject, ObservableObject, @unchecked Sendable {
    public static let shared = WatchSyncManager()

    @MainActor @Published public private(set) var activationState: WCSessionActivationState = .notActivated
    @MainActor @Published public private(set) var isReachable = false

    private let receiverProxy = WatchSyncReceiverProxy()

    private override init() {
        super.init()
    }

    public func activate() {
        guard WCSession.isSupported() else { return }

        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    public func setReceiver(_ receiver: @escaping @Sendable (HabitSyncPayload) async -> Void) {
        Task {
            await receiverProxy.setReceiver(receiver)
        }
    }

    public func sendAction(_ action: HabitSyncPayload.Action, for habitId: UUID, timestamp: Date = .now) {
        guard WCSession.isSupported() else { return }

        let session = WCSession.default
        let payload = HabitSyncPayload(habitId: habitId, action: action, timestamp: timestamp)

        if session.activationState != .activated {
            session.activate()
        }

        session.transferUserInfo(payload.dictionary)
    }

    @available(*, deprecated, message: "Use sendAction(_:for:) instead.")
    public func sendHabitUpdate(habitId: UUID, isCompleted: Bool, completedAt: Date = .now) {
        sendAction(.toggle(isCompleted: isCompleted, completedAt: completedAt), for: habitId, timestamp: completedAt)
    }

    private func processIncomingPayload(_ payloadDictionary: [String: Any]) {
        guard let payload = HabitSyncPayload(dictionary: payloadDictionary) else { return }

        Task(priority: .utility) {
            await receiverProxy.deliver(payload)
        }
    }

    private func updateReachabilityState(with session: WCSession) {
        Task { @MainActor in
            self.activationState = session.activationState
            self.isReachable = session.isReachable
        }
    }
}

extension WatchSyncManager: WCSessionDelegate {
    public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        updateReachabilityState(with: session)
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        updateReachabilityState(with: session)
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        processIncomingPayload(message)
    }

    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        processIncomingPayload(userInfo)
    }

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        processIncomingPayload(applicationContext)
    }

    #if os(iOS)
    public func sessionDidBecomeInactive(_ session: WCSession) {
        updateReachabilityState(with: session)
    }

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
