/// Musical scales defined as semitone offsets within an octave.
enum MusicalScale {
  pentatonic('Pentatonic', [0, 2, 4, 7, 9]),
  major('Major', [0, 2, 4, 5, 7, 9, 11]),
  minor('Minor', [0, 2, 3, 5, 7, 8, 10]),
  chromatic('Chromatic', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]);

  final String label;
  final List<int> semitones;

  const MusicalScale(this.label, this.semitones);
}
