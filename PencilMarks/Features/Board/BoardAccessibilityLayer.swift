// What VoiceOver finds on the board: one element per square, grouped
// block by block and read row by row, laid over the drawn squares.

import SwiftUI

/// Invisible elements over a board's squares, one per square, so VoiceOver
/// can read and mark them. Touches pass through to the canvas below.
struct BoardAccessibilityLayer: View {
    let session: GridPuzzleSession
    let geometry: BoardGeometry

    var body: some View {
        let evaluation = session.evaluation
        let definition = session.definition
        ZStack(alignment: .topLeading) {
            ForEach(geometry.blocks, id: \.self) { block in
                if let frame = geometry.frame(of: block) {
                    BoardBlockElements(
                        block: block,
                        label: BoardDescriptions.blockLabel(
                            rowCategory: categoryName(block.rowCategory, definition),
                            columnCategory: categoryName(block.columnCategory, definition)),
                        rowNames: itemNames(block.rowCategory, definition),
                        columnNames: itemNames(block.columnCategory, definition),
                        values: values(of: block, evaluation: evaluation),
                        cell: geometry.cell,
                        onActivate: { session.cycleMark(at: $0) })
                        .equatable()
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .frame(width: geometry.contentSize.width, height: geometry.contentSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func categoryName(_ category: Int, _ definition: GridDefinition) -> String {
        definition.categories.indices.contains(category) ? definition.categories[category].name : ""
    }

    private func itemNames(_ category: Int, _ definition: GridDefinition) -> [String] {
        definition.categories.indices.contains(category) ? definition.categories[category].items : []
    }

    /// The spoken state of every square of a block, row by row.
    private func values(of block: GridBlock, evaluation: GridEvaluation) -> [[String]] {
        (0..<geometry.itemCount).map { row in
            (0..<geometry.itemCount).map { column in
                let address = block.address(rowItem: row, columnItem: column)
                return BoardDescriptions.cellValue(mark: evaluation.mark(at: address),
                                                   isConflict: evaluation.conflicts.contains(address))
            }
        }
    }
}

/// The elements of one block. Equal when nothing VoiceOver would say has
/// changed, so marking a square only rebuilds the blocks it touched.
private struct BoardBlockElements: View, Equatable {
    let block: GridBlock
    let label: String
    let rowNames: [String]
    let columnNames: [String]
    let values: [[String]]
    let cell: CGFloat
    let onActivate: (CellAddress) -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.block == rhs.block && lhs.label == rhs.label && lhs.rowNames == rhs.rowNames
            && lhs.columnNames == rhs.columnNames && lhs.values == rhs.values && lhs.cell == rhs.cell
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(values.enumerated()), id: \.offset) { row, rowValues in
                HStack(spacing: 0) {
                    ForEach(Array(rowValues.enumerated()), id: \.offset) { column, value in
                        Color.clear
                            .frame(width: cell, height: cell)
                            .accessibilityElement()
                            .accessibilityLabel(BoardDescriptions.cellLabel(
                                rowItem: rowNames.indices.contains(row) ? rowNames[row] : "",
                                columnItem: columnNames.indices.contains(column) ? columnNames[column] : ""))
                            .accessibilityValue(value)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction {
                                onActivate(block.address(rowItem: row, columnItem: column))
                            }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// Elements over the small overview: one button per block, which opens it.
struct BoardOverviewAccessibilityLayer: View {
    let definition: GridDefinition
    let geometry: BoardGeometry
    let onOpen: (GridBlock) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(geometry.blocks, id: \.self) { block in
                if let frame = geometry.frame(of: block) {
                    Color.clear
                        .frame(width: frame.width, height: frame.height)
                        .accessibilityElement()
                        .accessibilityLabel(BoardDescriptions.blockLabel(
                            rowCategory: name(block.rowCategory), columnCategory: name(block.columnCategory)))
                        .accessibilityHint("Opens this section at full size")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { onOpen(block) }
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .frame(width: geometry.contentSize.width, height: geometry.contentSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func name(_ category: Int) -> String {
        definition.categories.indices.contains(category) ? definition.categories[category].name : ""
    }
}
