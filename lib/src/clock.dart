/// Injectable clock so policies are unit-testable.
typedef Now = DateTime Function();
DateTime systemNow() => DateTime.now();
