// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class ProjectTests: XCTestCase {

    private func song(_ source: Song? = nil) -> Song {
        Song(id: UUID(), date: Date(), title: "Test", draft: Draft(style: "Pop"), favorite: true, sourceID: source?.id)
    }

    func testTreeAndSuggestionsUseOnlyRealLinks() throws {
        let root = song()
        let child = song(root)
        let leaf = song(child)
        let sibling = song(root)
        let independent = song()
        let songs = [leaf, child, sibling, root, independent]
        let groups = VersionTree.suggestions(songs, catalog: ProjectCatalog())
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups.first?.tracks, [root.id, child.id, leaf.id, sibling.id])
        let visible = VersionTree.rows(songs, collapsed: [child.id])
        XCTAssertEqual(visible.map(\.id), [root.id, child.id, sibling.id, independent.id])
        XCTAssertEqual(visible.map(\.depth), [0, 1, 1, 0])
        let afterRemoval = VersionTree.rows([leaf, root, sibling])
        XCTAssertEqual(afterRemoval.map(\.id), [leaf.id, root.id, sibling.id])
        var cycle = root
        cycle.sourceID = leaf.id
        XCTAssertEqual(VersionTree.rows([cycle, leaf, child]).count, 3)
    }

    func testProjectsPersistRolesAndBatchMoves() throws {
        let root = song()
        let child = song(root)
        let leaf = song(child)
        let songs = [root, child, leaf]
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let file = folder.appending(path: "projects.json")
        let repository = LibraryRepository(catalogURL: file)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        var catalog = try repository.loadCatalog()
        XCTAssertTrue(catalog.projects.isEmpty)
        let first = MusicProject(name: " One ", tracks: Set(songs.map(\.id)))
        let second = MusicProject(name: "Two")
        try catalog.apply(.create(first), songs: songs)
        try catalog.apply(.create(second), songs: songs)
        XCTAssertEqual(catalog.project(first.id)?.name, "One")
        XCTAssertEqual(catalog.project(first.id)?.original, root.id)
        try catalog.apply(.master(first.id, root.id), songs: songs)
        try catalog.apply(.master(first.id, leaf.id), songs: songs)
        try catalog.apply(.rename(second.id, "Album"), songs: songs)
        try repository.saveCatalog(catalog)
        var reopened = try LibraryRepository(catalogURL: file).loadCatalog()
        XCTAssertEqual(reopened, catalog)
        XCTAssertEqual(reopened.project(first.id)?.master, leaf.id)
        XCTAssertTrue(VersionTree.suggestions(songs, catalog: reopened).isEmpty)
        try reopened.apply(.move([child.id, leaf.id], second.id), songs: songs)
        XCTAssertNil(reopened.project(first.id)?.master)
        XCTAssertEqual(reopened.project(first.id)?.original, root.id)
        XCTAssertEqual(reopened.project(second.id)?.tracks, [child.id, leaf.id])
        XCTAssertEqual(reopened.project(second.id)?.original, child.id)
        XCTAssertThrowsError(try reopened.apply(.original(first.id, leaf.id), songs: songs))
        try reopened.apply(.move([leaf.id], nil), songs: songs)
        XCTAssertNil(reopened.containing(leaf.id))
        try reopened.apply(.delete(first.id), songs: songs)
        XCTAssertNil(reopened.containing(root.id))
        XCTAssertTrue(root.favorite)
        reopened.reconcile([leaf])
        XCTAssertNil(reopened.project(second.id)?.original)
        XCTAssertTrue(reopened.project(second.id)?.tracks.isEmpty == true)
    }

    @MainActor
    func testSavedVersionAndReopenedLibrary() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let repository = LibraryRepository(catalogURL: file)
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: PlayerService(), library: repository)
        let root = song()
        var child = song(root)
        child.operation = .cover
        let tracks = [root, child]
        defer {
            try? FileManager.default.removeItem(at: file)
            for track in tracks {
                try? FileManager.default.removeItem(at: track.audio.deletingLastPathComponent())
            }
        }
        let audio = wav(value: 2, seconds: 1)
        for track in tracks {
            try FileManager.default.createDirectory(at: track.audio.deletingLastPathComponent(), withIntermediateDirectories: true)
            try audio.write(to: track.audio)
        }
        let project = MusicProject(name: "Test")
        XCTAssertTrue(provider.changeProject(.create(project)))
        try provider.publish(root, destination: .project(project.id))
        provider.start("Cover")
        try provider.publish(child)
        provider.finish()
        let reopened = StudioProvider(process: ProcessService(), models: OfflineModels(), player: PlayerService(), library: repository)
        reopened.activate()
        let saved = try XCTUnwrap(reopened.state.catalog.project(project.id))
        XCTAssertEqual(saved.tracks, [root.id, child.id])
        XCTAssertEqual(saved.original, root.id)
        XCTAssertEqual(try Data(contentsOf: root.audio), audio)
        XCTAssertEqual(try Data(contentsOf: child.audio), audio)
    }

    @MainActor
    func testPublicationAndParentDeletion() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let repository = LibraryRepository(catalogURL: folder.appending(path: "projects.json"), moveToTrash: { _ in })
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: PlayerService(), library: repository)
        let root = song()
        let child = song(root)
        let independent = song(root)
        provider.state.songs = [root, child, independent]
        let project = MusicProject(name: "Versions", tracks: [root.id])
        XCTAssertTrue(provider.changeProject(.create(project)))
        provider.assignPublished(child, destination: .inherit)
        provider.assignPublished(independent, destination: .unassigned)
        XCTAssertNil(provider.state.catalog.containing(independent.id))
        XCTAssertTrue(provider.changeProject(.master(project.id, child.id)))
        provider.trash(root)
        let saved = try XCTUnwrap(repository.loadCatalog().project(project.id))
        XCTAssertNil(saved.original)
        XCTAssertEqual(saved.tracks, [child.id])
        XCTAssertEqual(saved.master, child.id)
        XCTAssertTrue(provider.state.songs.contains(child))
        XCTAssertTrue(provider.changeProject(.delete(project.id)))
        XCTAssertTrue(provider.state.songs.contains(child))
    }

    @MainActor
    func testCopyIntoNewProjectAndDeleteProject() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository(catalogURL: file)
        )
        let navigation = CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>(nil)
        let model = StudioViewModel(provider: provider, navigation: navigation)
        let root = song()
        provider.state.songs = [root]
        let project = MusicProject(name: "Original", tracks: [root.id])
        XCTAssertTrue(model.changeProject(.create(project)))
        model.startVersion(try XCTUnwrap(model.state.catalog.project(project.id)))
        var copy = try XCTUnwrap(model.copyOptions)
        XCTAssertEqual(copy.source.id, root.id)
        XCTAssertEqual(copy.destination, .inherit)
        copy.creatingProject = true
        copy.projectName = "Alternate"
        model.applyCopy(copy)
        let target = try XCTUnwrap(model.state.catalog.projects.last)
        XCTAssertEqual(target.name, "Alternate")
        XCTAssertEqual(model.destination, .project(target.id))
        XCTAssertEqual(model.state.catalog.containing(root.id)?.id, project.id)
        let version = song(root)
        provider.state.songs.append(version)
        provider.assignPublished(version, destination: model.destination)
        XCTAssertEqual(provider.state.catalog.containing(version.id)?.id, target.id)
        model.open(.project(target.id))
        XCTAssertTrue(model.changeProject(.delete(target.id)))
        XCTAssertEqual(navigation.value, .library)
        XCTAssertEqual(model.destination, .unassigned)
        XCTAssertEqual(model.state.songs.count, 2)
    }

    @MainActor
    func testPlaybackTicksDoNotRefreshProjectMenus() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let player = TestPlayer()
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: player,
            library: LibraryRepository(catalogURL: file)
        )
        let root = song()
        let child = song(root)
        provider.state.songs = [root, child]
        let project = MusicProject(name: "Versions", tracks: [root.id, child.id])
        XCTAssertTrue(provider.changeProject(.create(project)))
        provider.play(root)
        var updates = 0
        var positions: [TimeInterval] = []
        let stateSubscription = provider.publisher.sink { updates += 1 }
        let timeSubscription = provider.playbackPosition.sink { positions.append($0) }
        defer {
            stateSubscription.cancel()
            timeSubscription.cancel()
        }
        for tick in 1...8 {
            player.position = Double(tick) / 4
            provider.updatePlayback()
        }
        XCTAssertEqual(positions.count, 9)
        XCTAssertEqual(positions.last, 2)
        XCTAssertEqual(updates, 0)
        XCTAssertTrue(provider.changeProject(.master(project.id, child.id)))
        XCTAssertTrue(provider.changeProject(.original(project.id, child.id)))
        XCTAssertEqual(updates, 2)
        XCTAssertEqual(provider.state.catalog.project(project.id)?.master, child.id)
        XCTAssertEqual(provider.state.catalog.project(project.id)?.original, child.id)
        XCTAssertEqual(provider.state.current, root)
        XCTAssertTrue(player.playing)
        provider.seek(7)
        XCTAssertEqual(positions.last, 7)
        XCTAssertEqual(updates, 2)
        player.playing = false
        provider.updatePlayback()
        XCTAssertFalse(provider.state.playing)
        XCTAssertEqual(updates, 3)
    }

    @MainActor
    func testDamagedCatalogCannotBeOverwritten() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let data = Data("invalid".utf8)
        try data.write(to: file)
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository(catalogURL: file)
        )
        XCTAssertThrowsError(try provider.loadProjects())
        XCTAssertFalse(provider.changeProject(.create(MusicProject(name: "Test"))))
        XCTAssertEqual(try Data(contentsOf: file), data)
    }

}
