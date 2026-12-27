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

}
