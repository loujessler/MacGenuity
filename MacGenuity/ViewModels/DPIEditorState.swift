/// Readback can arrive while the user is editing the sensitivity or bitmap.
struct DPIEditorState {
    private var confirmed: DeviceDPIState
    var draft: DeviceDPIState

    init(confirmed: DeviceDPIState = .default) {
        self.confirmed = confirmed
        draft = confirmed
    }

    var hasChanges: Bool { draft != confirmed }

    mutating func receive(_ state: DeviceDPIState) {
        if !hasChanges { draft = state }
        confirmed = state
    }
}
