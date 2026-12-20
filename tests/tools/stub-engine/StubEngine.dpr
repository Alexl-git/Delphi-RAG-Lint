program StubEngine;

{$APPTYPE CONSOLE}

/// <summary>The dedicated stub engine for tests that need "an engine that fails": prints
/// FATAL: stub engine and exits 3, whatever its arguments are.</summary>
/// <remarks>Replaces any Windows system tool used as a fake engine (one of them treats
/// its first argument as a new computer name). Guard: DLT.Hyg.HostSweep. Built by
/// tests\dltester\build_dltester.ps1 into tests\dltester\Win64\Debug\stub-engine.exe.</remarks>

const
  STUB_EXIT_CODE = 3;

begin
  Writeln('FATAL: stub engine');
  ExitCode:= STUB_EXIT_CODE;
end.
