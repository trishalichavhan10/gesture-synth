import 'dart:math';

enum MusicalKeyRoot {
  c('C', 0),
  d('D', 2),
  e('E', 4),
  f('F', 5),
  g('G', 7),
  a('A', 9),
  b('B', 11);

  final String label;
  final int semitoneOffset;

  const MusicalKeyRoot(this.label, this.semitoneOffset);
}

enum KeyMode {
  major('Major', [0, 2, 4, 5, 7, 9, 11]),
  minor('Minor', [0, 2, 3, 5, 7, 8, 10]);

  final String label;
  final List<int> semitones;

  const KeyMode(this.label, this.semitones);
}

class MusicalKey {
  final MusicalKeyRoot root;
  final KeyMode mode;

  const MusicalKey({
    this.root = MusicalKeyRoot.c,
    this.mode = KeyMode.major,
  });

  String get label => '${root.label} ${mode.label}';

  MusicalKey copyWith({MusicalKeyRoot? root, KeyMode? mode}) {
    return MusicalKey(
      root: root ?? this.root,
      mode: mode ?? this.mode,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MusicalKey && other.root == root && other.mode == mode;

  @override
  int get hashCode => Object.hash(root, mode);
}

class ChordInfo {
  /// Display chord name such as "C", "Am", or "Bdim".
  final String name;

  /// Roman numeral such as "I", "ii", "vi", or "vii°".
  final String roman;

  /// 1-based diatonic degree (1..7).
  final int degree;

  /// MIDI note numbers for the triad (root, 3rd, 5th).
  final List<int> midiNotes;

  /// Triad frequencies in Hz.
  final List<double> freqs;

  const ChordInfo({
    required this.name,
    required this.roman,
    required this.degree,
    required this.midiNotes,
    required this.freqs,
  });

  String get displayLabel => '$name ($roman)';
}

const List<String> _pitchClasses = [
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
];

const List<String> _upperRomans = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII'];
const List<String> _lowerRomans = ['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii'];

/// Converts a MIDI note number to equal-temperament frequency (A4 = MIDI 69 = 440 Hz).
double midiToFreq(int midi) => 440.0 * pow(2.0, (midi - 69) / 12.0).toDouble();

/// Pure-Dart builder returning the 7 diatonic triads for [key].
///
/// Major: I, ii, iii, IV, V, vi, vii°
/// Minor: i, ii°, III, iv, v, VI, VII
List<ChordInfo> buildDiatonicChords(MusicalKey key, {int baseOctave = 3}) {
  final scale = key.mode.semitones;
  final rootMidiBase = (baseOctave + 1) * 12 + key.root.semitoneOffset;

  int degreeMidi(int scaleIndex) {
    final octaves = scaleIndex ~/ 7;
    final idx = scaleIndex % 7;
    return rootMidiBase + octaves * 12 + scale[idx];
  }

  return [
    for (var i = 0; i < 7; i++)
      _buildTriad(
        index: i,
        rootMidi: degreeMidi(i),
        thirdMidi: degreeMidi(i + 2),
        fifthMidi: degreeMidi(i + 4),
      ),
  ];
}

ChordInfo _buildTriad({
  required int index,
  required int rootMidi,
  required int thirdMidi,
  required int fifthMidi,
}) {
  final thirdInterval = thirdMidi - rootMidi;
  final fifthInterval = fifthMidi - rootMidi;
  final noteName = _pitchClasses[((rootMidi % 12) + 12) % 12];

  final String name;
  final String roman;
  if (thirdInterval == 3 && fifthInterval == 6) {
    name = '${noteName}dim';
    roman = '${_lowerRomans[index]}°';
  } else if (thirdInterval == 3) {
    name = '${noteName}m';
    roman = _lowerRomans[index];
  } else {
    name = noteName;
    roman = _upperRomans[index];
  }

  final midi = [rootMidi, thirdMidi, fifthMidi];
  return ChordInfo(
    name: name,
    roman: roman,
    degree: index + 1,
    midiNotes: midi,
    freqs: [for (final m in midi) midiToFreq(m)],
  );
}
