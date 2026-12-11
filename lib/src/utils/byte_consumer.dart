import 'dart:collection';
import 'dart:typed_data';

class ByteConsumer {
  final _queue = ListQueue<List<int>>();

  final _consumed = ListQueue<List<int>>();

  var _currentOffset = 0;

  var _length = 0;

  var _totalConsumed = 0;

  void add(String data) {
    if (data.isEmpty) return;
    final runes = _codePoints(data);
    _queue.addLast(runes);
    _length += runes.length;
  }

  /// [data]'s code points, as [String.runes] gives them (an unpaired
  /// surrogate stays as it is), but over ten times faster than
  /// `runes.toList()`.
  static List<int> _codePoints(String data) {
    final out = Uint32List(data.length);
    var j = 0;
    for (var i = 0; i < data.length; i++) {
      var unit = data.codeUnitAt(i);
      if (unit >= 0xD800 && unit <= 0xDBFF && i + 1 < data.length) {
        final low = data.codeUnitAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          unit = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
          i++;
        }
      }
      out[j++] = unit;
    }
    return j == out.length ? out : Uint32List.sublistView(out, 0, j);
  }

  int peek() {
    final data = _queue.first;
    if (_currentOffset < data.length) {
      return data[_currentOffset];
    } else {
      final result = consume();
      rollback();
      return result;
    }
  }

  int consume() {
    final data = _queue.first;

    if (_currentOffset >= data.length) {
      _consumed.add(_queue.removeFirst());
      _currentOffset -= data.length;
      return consume();
    }

    _length--;
    _totalConsumed++;
    return data[_currentOffset++];
  }

  /// Rolls back the last [n] call.
  void rollback([int n = 1]) {
    _currentOffset -= n;
    _totalConsumed -= n;
    _length += n;
    while (_currentOffset < 0) {
      final rollback = _consumed.removeLast();
      _queue.addFirst(rollback);
      _currentOffset += rollback.length;
    }
  }

  /// Rolls back to the state when this consumer had [length] bytes.
  void rollbackTo(int length) {
    rollback(length - _length);
  }

  /// The number of code points from the current position, in the current
  /// block only, before the first one that's [escape] or at most [maxControl]:
  /// a run of printable characters [block] holds from [offset]. 0 at the end
  /// of a block; [consume] moves to the next one.
  int printableRunLength(int maxControl, int escape) {
    final data = _queue.first;
    var i = _currentOffset;
    while (i < data.length) {
      final c = data[i];
      if (c <= maxControl || c == escape) break;
      i++;
    }
    return i - _currentOffset;
  }

  /// The block being read; see [printableRunLength].
  List<int> get block => _queue.first;

  /// The position in [block].
  int get offset => _currentOffset;

  /// Consumes [n] code points of the current block.
  void skip(int n) {
    _currentOffset += n;
    _length -= n;
    _totalConsumed += n;
  }

  int get length => _length;

  int get totalConsumed => _totalConsumed;

  bool get isEmpty => _length == 0;

  bool get isNotEmpty => _length != 0;

  /// Unreferences data blocks that have been consumed. After calling this
  /// method, the consumer will not be able to roll back to consumed blocks.
  void unrefConsumedBlocks() {
    _consumed.clear();
  }

  /// Resets the consumer to its initial state.
  void reset() {
    _queue.clear();
    _consumed.clear();
    _currentOffset = 0;
    _totalConsumed = 0;
    _length = 0;
  }
}

// void main() {
//   final consumer = ByteConsumer();
//   consumer.add(Uint8List.fromList([1, 2, 3]));
//   consumer.add(Uint8List.fromList([4, 5, 6]));

//   while (consumer.isNotEmpty) {
//     print(consumer.consume());
//   }

//   consumer.rollback(5);

//   while (consumer.isNotEmpty) {
//     print(consumer.consume());
//   }

//   consumer.rollbackTo(3);

//   while (consumer.isNotEmpty) {
//     print(consumer.consume());
//   }
// }
