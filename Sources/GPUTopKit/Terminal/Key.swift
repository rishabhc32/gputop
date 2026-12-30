/// A key press or mouse action.
enum Key: Equatable {
  case character(Character)
  case control(Character)
  case function(Int)
  case up
  case down
  case left
  case right
  case pageUp
  case pageDown
  case home
  case end
  case enter
  case escape
  case backspace
  case click(column: Int, row: Int)

  /// A turn of the mouse wheel: negative is up.
  case scroll(Int)
}
