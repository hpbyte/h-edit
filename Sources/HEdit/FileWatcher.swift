import Foundation

final class FileWatcher {
    private struct FileFingerprint: Equatable {
        let inode: UInt64
        let size: UInt64
        let modifiedTime: TimeInterval
    }

    private let url: URL
    private let onChange: () -> Void
    private let queue = DispatchQueue(label: "dev.hedit.filewatcher", qos: .utility)

    private var fileSource: DispatchSourceFileSystemObject?
    private var dirSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private var lastFingerprint: FileFingerprint?
    private var isStopped = false

    init(url: URL, onChange: @escaping () -> Void) {
        self.url = url.standardizedFileURL
        self.onChange = onChange
        self.lastFingerprint = Self.fingerprint(for: self.url)
        start()
    }

    deinit {
        stop()
    }

    func stop() {
        queue.sync {
            isStopped = true
            debounceWorkItem?.cancel()
            debounceWorkItem = nil
            cancelFileSource()
            cancelDirSource()
        }
    }

    func refreshFingerprint() {
        queue.async { [weak self] in
            guard let self, !self.isStopped else { return }
            self.lastFingerprint = Self.fingerprint(for: self.url)
        }
    }

    private func start() {
        queue.async { [weak self] in
            guard let self, !self.isStopped else { return }
            self.attachFileSource()
            self.attachDirSource()
        }
    }

    private func attachFileSource() {
        cancelFileSource()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .attrib, .rename, .delete],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            let flags = source.data
            if flags.contains(.rename) || flags.contains(.delete) {
                self.cancelFileSource()
            }
            self.scheduleCheck()
        }
        source.setCancelHandler {
            close(fd)
        }
        fileSource = source
        source.resume()
    }

    private func attachDirSource() {
        cancelDirSource()
        let parentURL = url.deletingLastPathComponent()
        let fd = open(parentURL.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            self.scheduleCheck()
        }
        source.setCancelHandler {
            close(fd)
        }
        dirSource = source
        source.resume()
    }

    private func scheduleCheck() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isStopped else { return }
            self.checkForChanges()
        }
        debounceWorkItem = work
        queue.asyncAfter(deadline: .now() + .milliseconds(120), execute: work)
    }

    private func checkForChanges() {
        guard let current = Self.fingerprint(for: url) else { return }

        if fileSource == nil || current.inode != lastFingerprint?.inode {
            attachFileSource()
        }

        if current != lastFingerprint {
            lastFingerprint = current
            DispatchQueue.main.async { [weak self] in
                self?.onChange()
            }
        }
    }

    private func cancelFileSource() {
        fileSource?.cancel()
        fileSource = nil
    }

    private func cancelDirSource() {
        dirSource?.cancel()
        dirSource = nil
    }

    private static func fingerprint(for url: URL) -> FileFingerprint? {
        var st = stat()
        guard stat(url.path, &st) == 0 else { return nil }
        let modTime = TimeInterval(st.st_mtimespec.tv_sec) + TimeInterval(st.st_mtimespec.tv_nsec) / 1_000_000_000.0
        return FileFingerprint(inode: st.st_ino, size: UInt64(st.st_size), modifiedTime: modTime)
    }
}
