// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

final class ProcessService {

    // MARK: - Private methods
    private func makeProcess(_ command: Command) -> Process {
        let process = Process()
        process.executableURL = command.executable
        process.arguments = command.arguments
        process.standardInput = FileHandle.nullDevice
        return process
    }

}

// MARK: - ProcessServiceProtocol
extension ProcessService: ProcessServiceProtocol {

    func stream(_ command: Command) -> (AsyncStream<ProcessOutput>, ProcessHandle) {
        let process = makeProcess(command)
        let handle = ProcessHandle(process: process)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        let (stream, continuation) = AsyncStream<ProcessOutput>.makeStream(bufferingPolicy: .unbounded)
        let splitter = LineSplitter()
        let state = StreamState()
        let reader = pipe.fileHandleForReading

        let finish: (Int32) -> Void = { status in
            guard state.claimFinish() else {
                return
            }
            reader.readabilityHandler = nil
            let rest = splitter.flush()
            if rest.isEmpty == false {
                continuation.yield(.lines(rest))
            }
            continuation.yield(.exit(status: status))
            continuation.finish()
        }

        reader.readabilityHandler = { fileHandle in
            let data = fileHandle.availableData
            guard data.isEmpty == false else {
                if let status = state.markEndOfFile() {
                    finish(status)
                }
                return
            }
            let lines = splitter.append(data)
            if lines.isEmpty == false {
                continuation.yield(.lines(lines))
            }
        }

        process.terminationHandler = { process in
            let status = process.terminationStatus
            if state.markExited(status) {
                finish(status)
            } else {
                // A grandchild (if present) may keep the pipe open, the stream doesn't wait for it
                DispatchQueue.global().asyncAfter(deadline: .now() + Constants.pipeDrainTimeout) {
                    finish(status)
                }
            }
        }

        do {
            try process.run()
        } catch {
            reader.readabilityHandler = nil
            continuation.yield(.lines([Localizations.Error.launchFailed(command.executable.lastPathComponent, error.localizedDescription)]))
            continuation.yield(.exit(status: Constants.launchFailureStatus))
            continuation.finish()
            return (stream, handle)
        }
        // The child owns the write end now; closing ours lets EOF arrive once it exits
        try? pipe.fileHandleForWriting.close()

        continuation.onTermination = { reason in
            if case .cancelled = reason {
                handle.cancel()
            }
        }
        return (stream, handle)
    }

}

private enum Constants {
    static let pipeDrainTimeout: TimeInterval = 2
    static let launchFailureStatus: Int32 = -1
}
