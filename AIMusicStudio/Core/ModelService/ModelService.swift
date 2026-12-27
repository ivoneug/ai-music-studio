// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import CryptoKit
import Foundation

protocol ModelServiceProtocol {
    func ready(_ model: MusicModel) -> Bool
    var transcriptionReady: Bool { get }
    func installTokenizer(update: @escaping @Sendable (Int, Int) async -> Void) async throws
    func installTranscriber(update: @escaping @Sendable (Int, Int) async -> Void) async throws
    func install(_ model: MusicModel, update: @escaping @Sendable (Int, Int) async -> Void) async throws
}

struct ModelFile {
    let name: String
    let size: Int
    let hash: String

    var destination: URL {
        StudioPaths.models.appending(path: name)
    }

    var installed: Bool {
        let sizeOnDisk = try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
        return sizeOnDisk == size
    }
}

final class ModelService {

    // MARK: - Properties
    private let miniMaxFiles: [ModelFile]

    // MARK: - Init/Deinit
    init() {
        let path = Bundle.main.url(forResource: "Models", withExtension: "tsv")
        let contents = path.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? String.empty
        miniMaxFiles = contents.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ")
            guard fields.count == 3, let size = Int(fields[1]) else {
                return nil
            }
            return ModelFile(name: "MiniMax-Music3-\(fields[0]).gguf", size: size, hash: String(fields[2]))
        }
    }

    // MARK: - Private methods
    private func verify(_ url: URL, file: ModelFile) throws {
        let input = try FileHandle(forReadingFrom: url)
        defer {
            try? input.close()
        }
        var hash = SHA256()
        while let block = try input.read(upToCount: Constants.blockSize), block.isEmpty == false {
            try Task.checkCancellation()
            hash.update(data: block)
        }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == file.hash else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }

}

// MARK: - ModelServiceProtocol
extension ModelService: ModelServiceProtocol {

    func ready(_ model: MusicModel) -> Bool {
        let files = model == .yue ? YueWeights.files : miniMaxFiles
        return files.count == model.fileCount && files.allSatisfy(\.installed)
    }

    func install(_ model: MusicModel, update: @escaping @Sendable (Int, Int) async -> Void) async throws {
        let files = model == .yue ? YueWeights.files : miniMaxFiles
        let base = model == .yue ? YueWeights.base : Constants.base
        guard files.count == model.fileCount else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try await download(files, base: base, update: update)
    }

    var transcriptionReady: Bool {
        YueWeights.transcription.allSatisfy(\.installed)
    }

    func installTranscriber(update: @escaping @Sendable (Int, Int) async -> Void) async throws {
        try await download(YueWeights.transcription, base: YueWeights.base, update: update)
    }

    func installTokenizer(update: @escaping @Sendable (Int, Int) async -> Void) async throws {
        try await download([YueWeights.encoder, YueWeights.tokenizer], base: YueWeights.base, update: update)
    }

    private func download(_ files: [ModelFile], base: String, update: @escaping @Sendable (Int, Int) async -> Void) async throws {
        let manager = FileManager.default
        try manager.createDirectory(at: StudioPaths.models, withIntermediateDirectories: true)
        for (index, file) in files.enumerated() where file.installed == false {
            try Task.checkCancellation()
            await update(index + 1, files.count)
            guard let url = URL(string: base + file.name) else {
                throw URLError(.badURL)
            }
            let (temporary, response) = try await URLSession.shared.download(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            try verify(temporary, file: file)
            if manager.fileExists(atPath: file.destination.path) {
                _ = try manager.replaceItemAt(file.destination, withItemAt: temporary)
            } else {
                try manager.moveItem(at: temporary, to: file.destination)
            }
        }
    }

}

private enum Constants {
    static let blockSize = 4 * 1024 * 1024
    static let base = "https://huggingface.co/Serveurperso/MiniMax-Music3-GGUF/resolve/d4f7a6402a4ca10c8b3ca2f648c8a46c103558bc/"
}
