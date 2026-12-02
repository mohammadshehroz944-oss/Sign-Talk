class TextComposer {
  String _text = '';
  String get text => _text;

  bool append(String gesture) {
    if (gesture == 'Space') {
      if (_text.isEmpty || _text.endsWith(' ')) return false;
      _text += ' ';
      return true;
    }
    if (RegExp(r'^[A-Z]$').hasMatch(gesture)) {
      _text += gesture;
      return true;
    }
    return false;
  }

  void clear() => _text = '';
  void delete() {
    if (_text.isNotEmpty) _text = _text.substring(0, _text.length - 1);
  }
}
