import Foundation
import IPTVCore
import IPTVDomain

/// Sequential FIFO offline VOD download coordinator with bounded retry (max 3) and file cleanup.
public actor VodDownloadCoordinator {
    private let downloadRepository: any DownloadRepository
    private let preferencesStore: any PreferencesStore
    private let eligibilityPolicy: DownloadEligibilityPolicy
    private let downloadsDirectory: URL
    private let session: URLSession
    private let maxRetries = 3
    private let retryDelayNanoseconds: UInt64 = 5_000_000_000

    private var activeTask: Task<Void, Never>?
    private var isProcessingQueue = false

    public init(
        downloadRepository: any DownloadRepository,
        preferencesStore: any PreferencesStore,
        eligibilityPolicy: DownloadEligibilityPolicy = DownloadEligibilityPolicy(),
        downloadsDirectory: URL? = nil,
        configuration: URLSessionConfiguration = .default
    ) {
        self.downloadRepository = downloadRepository
        self.preferencesStore = preferencesStore
        self.eligibilityPolicy = eligibilityPolicy
        if let downloadsDirectory {
            self.downloadsDirectory = downloadsDirectory
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            self.downloadsDirectory = docs.appendingPathComponent("OfflineVOD", isDirectory: true)
        }
        let delegate = SafeRedirectDelegate(maxRedirects: 5, allowPrivateHosts: false)
        self.session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
    }

    public func enqueue(
        playlist: Playlist,
        contentType: ContentType,
        contentId: String,
        title: String,
        sourceURL: URL,
        isOnWiFi: Bool = true
    ) async throws -> DownloadItem {
        let prefs = await preferencesStore.load()
        let availableBytes = availableDiskSpaceBytes()

        let decision = eligibilityPolicy.evaluate(
            playlist: playlist,
            contentType: contentType,
            sourceURL: sourceURL,
            isOnWiFi: isOnWiFi,
            wifiOnlyPreference: prefs.wifiOnlyDownloads,
            availableDiskBytes: availableBytes
        )

        if case .denied(let reason) = decision {
            throw AppError.storageError(reason)
        }

        let item = DownloadItem(
            playlistId: playlist.id,
            contentId: contentId,
            title: title,
            sourceURL: sourceURL,
            status: .queued
        )
        try await downloadRepository.upsertDownload(item)
        scheduleQueueProcessing()
        return item
    }

    public func pause(id: UUID) async throws {
        var items = try await downloadRepository.fetchDownloads()
        guard var target = items.first(where: { $0.id == id }) else { return }
        if target.status == .downloading {
            activeTask?.cancel()
            activeTask = nil
            isProcessingQueue = false
        }
        target.status = .paused
        try await downloadRepository.upsertDownload(target)
        items.removeAll()
        scheduleQueueProcessing()
    }

    public func resume(id: UUID) async throws {
        let items = try await downloadRepository.fetchDownloads()
        guard var target = items.first(where: { $0.id == id }) else { return }
        target.status = .queued
        target.retryCount = 0
        target.errorMessage = nil
        try await downloadRepository.upsertDownload(target)
        scheduleQueueProcessing()
    }

    public func delete(id: UUID) async throws {
        let items = try await downloadRepository.fetchDownloads()
        if let target = items.first(where: { $0.id == id }) {
            if target.status == .downloading {
                activeTask?.cancel()
                activeTask = nil
                isProcessingQueue = false
            }
            if let path = target.localFilePath {
                try? FileManager.default.removeItem(atPath: path)
            }
        }
        try await downloadRepository.deleteDownload(id: id)
        scheduleQueueProcessing()
    }

    // MARK: - Sequential Queue

    private func scheduleQueueProcessing() {
        guard !isProcessingQueue else { return }
        isProcessingQueue = true
        activeTask = Task { [weak self] in
            await self?.processQueueLoop()
        }
    }

    private func processQueueLoop() async {
        defer {
            isProcessingQueue = false
            activeTask = nil
        }

        while !Task.isCancelled {
            guard let items = try? await downloadRepository.fetchDownloads(),
                  var next = items.first(where: { $0.status == .queued }) else {
                return
            }

            next.status = .downloading
            next.errorMessage = nil
            try? await downloadRepository.upsertDownload(next)

            let succeeded = await executeDownloadWithRetry(&next)
            if !succeeded && Task.isCancelled {
                return
            }
        }
    }

    private func executeDownloadWithRetry(_ item: inout DownloadItem) async -> Bool {
        while item.retryCount < maxRetries && !Task.isCancelled {
            do {
                try FileManager.default.createDirectory(at: downloadsDirectory, withIntermediateDirectories: true)
                let (tempURL, response) = try await session.download(from: item.sourceURL)

                if let httpResp = response as? HTTPURLResponse, !(200...299).contains(httpResp.statusCode) {
                    throw AppError.providerUnavailable(statusCode: httpResp.statusCode)
                }

                let ext = item.sourceURL.pathExtension.isEmpty ? "mp4" : item.sourceURL.pathExtension
                let destinationURL = downloadsDirectory.appendingPathComponent("\(item.id.uuidString).\(ext)")
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.moveItem(at: tempURL, to: destinationURL)

                let attrs = try? FileManager.default.attributesOfItem(atPath: destinationURL.path)
                let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

                item.localFilePath = destinationURL.path
                item.bytesDownloaded = size
                item.totalBytes = size
                item.status = .completed
                item.errorMessage = nil
                try? await downloadRepository.upsertDownload(item)
                return true
            } catch {
                if Task.isCancelled {
                    return false
                }
                item.retryCount += 1
                item.errorMessage = LogRedactor.redact(message: error.localizedDescription)
                if item.retryCount >= maxRetries {
                    item.status = .failed
                    try? await downloadRepository.upsertDownload(item)
                    return false
                }
                try? await downloadRepository.upsertDownload(item)
                try? await Task.sleep(nanoseconds: retryDelayNanoseconds)
            }
        }
        return false
    }

    private func availableDiskSpaceBytes() -> Int64 {
        let values = try? downloadsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
