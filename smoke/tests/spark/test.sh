# Smoke test: SPARK (GNAT, gprbuild, GNATprove).
# covers: spark
# commands: gnat gprbuild gnatprove
# version: gnatprove --version | head -1
# budget: 600
#
# Shows: GNATprove proves a maximum function's quantified postcondition
# through a loop invariant, with absence of runtime errors, at level 2;
# gprbuild builds and runs a program using it; GNATprove reports a possible
# overflow.  Does not show: the auxiliary GNAT tools listed as exclusions.

project() {
  cat > p.gpr <<'G'
project P is
   for Source_Dirs use (".");
   for Object_Dir use "obj";
   for Main use ("main.adb");
end P;
G
  cat > maxes.ads <<'A'
package Maxes with SPARK_Mode is
   type Arr is array (Positive range <>) of Integer;
   function Max (A : Arr) return Integer
     with Pre  => A'Length > 0,
          Post => (for all I in A'Range => A (I) <= Max'Result)
                  and (for some I in A'Range => A (I) = Max'Result);
end Maxes;
A
  cat > maxes.adb <<'A'
package body Maxes with SPARK_Mode is
   function Max (A : Arr) return Integer is
      M : Integer := A (A'First);
   begin
      for I in A'Range loop
         if A (I) > M then
            M := A (I);
         end if;
         pragma Loop_Invariant
           ((for all J in A'First .. I => A (J) <= M)
            and (for some J in A'First .. I => A (J) = M));
      end loop;
      return M;
   end Max;
end Maxes;
A
  cat > main.adb <<'A'
with Ada.Text_IO; with Maxes; use Maxes;
procedure Main is
begin
   Ada.Text_IO.Put_Line ("max=" & Integer'Image (Max ((3, 9, 4))));
end Main;
A
}

## pos_prove: every check is proved at level 2
pos_prove() {
  project
  run gnatprove -P p.gpr --level=2 --report=all
  want_ok
  want_out 'postcondition proved'
  want_out 'loop invariant (initialization |preservation )?proved'
  want_no_out '(medium|high):'
}

## func_build_run: gprbuild builds the program, and it prints 9
func_build_run() {
  project
  run gprbuild -q -P p.gpr
  want_ok
  run ./obj/main
  want_out 'max= 9'
}

## neg_overflow: a possible overflow is reported
neg_overflow() {
  printf 'project Q is\n   for Source_Dirs use (".");\n   for Object_Dir use "obj";\nend Q;\n' > q.gpr
  printf 'package Adds with SPARK_Mode is\n   function Add (X, Y : Integer) return Integer is (X + Y);\nend Adds;\n' > adds.ads
  run gnatprove -P q.gpr --level=2 --report=all
  want_out '(medium|high): overflow check might fail'
}
