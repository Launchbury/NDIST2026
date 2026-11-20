# Smoke test: Java 21 (Amazon Corretto).
# covers: java
# commands: java javac
# version: java -version 2>&1
# budget: 120
#
# Shows: javac compiles Java 21 (a record, a stream) and java runs it; javac
# rejects a type error.  Does not show: anything about the JVM tools that run
# on it, which have tests of their own.

## pos_compile_run: a Java 21 program compiles and prints the right sum
pos_compile_run() {
  cat > Main.java <<'J'
import java.util.stream.IntStream;
public class Main {
  record Pair(int a, int b) { int sum() { return a + b; } }
  public static void main(String[] args) {
    int s = IntStream.rangeClosed(1, 100).map(i -> new Pair(i, 0).sum()).sum();
    System.out.println("sum=" + s);
  }
}
J
  run javac Main.java
  want_ok
  run java Main
  want_ok
  want_out '^sum=5050$'
}

## neg_type_error: javac rejects a type error
neg_type_error() {
  printf 'public class Bad { public static void main(String[] a) { int x = "no"; } }\n' > Bad.java
  run javac Bad.java
  want_fail
  want_out 'incompatible types'
}
