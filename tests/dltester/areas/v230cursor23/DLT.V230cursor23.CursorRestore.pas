unit DLT.V230cursor23.CursorRestore;

/// <summary>Tests of screen-cursor-not-restored.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230cursor23')]
  TDLV230CursorRestoreTest = class
  public
    /// <summary>A busy Screen.Cursor with a plain restore, no restore, or an Exit before the try is reported; a restore in
    /// a finally (after the set or around it), a saved-cursor variable restored in the finally and a cursor guard are
    /// silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210medbug1.Common;

// positive-control: screen-cursor-not-restored
procedure TDLV230CursorRestoreTest.HitsAndNegatives;
begin
  TShapeFixture.Check('screen-cursor-not-restored', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure Plain;',
    'begin',
    '  Screen.Cursor:= crHourGlass;  // HIT',
    '  Work;',
    '  Screen.Cursor:= crDefault;',
    'end;',
    'procedure NoRestore;',
    'begin',
    '  Screen.Cursor:= crSQLWait;  // HIT',
    '  Work;',
    'end;',
    'procedure ExitFirst(Bad: Boolean);',
    'begin',
    '  Screen.Cursor:= crHourGlass;  // HIT',
    '  if Bad then Exit;',
    '  try',
    '    Work;',
    '  finally',
    '    Screen.Cursor:= crDefault;',
    '  end;',
    'end;',
    'procedure InExcept;',
    'begin',
    '  try',
    '    Screen.Cursor:= crHourGlass;  // HIT',
    '    Work;',
    '  except',
    '    Screen.Cursor:= crDefault;',
    '  end;',
    'end;',
    'procedure Finally1;',
    'begin',
    '  Screen.Cursor:= crHourGlass;',
    '  try',
    '    Work;',
    '  finally',
    '    Screen.Cursor:= crDefault;',
    '  end;',
    'end;',
    'procedure Finally2;',
    'begin',
    '  try',
    '    Screen.Cursor:= crHourGlass;',
    '    Work;',
    '  finally',
    '    Screen.Cursor:= crDefault;',
    '  end;',
    'end;',
    'procedure Saved;',
    'var',
    '  LOld: TCursor;',
    'begin',
    '  LOld:= Screen.Cursor;',
    '  Screen.Cursor:= crHourGlass;',
    '  try',
    '    Work;',
    '  finally',
    '    Screen.Cursor:= LOld;',
    '  end;',
    'end;',
    'procedure Guard;',
    'var',
    '  LGuard: IInterface;',
    'begin',
    '  LGuard:= TCursorGuard.Hourglass;',
    '  Work;',
    'end;',
    'procedure Default1;',
    'begin',
    '  Screen.Cursor:= crDefault;',
    'end;',
    'end.'], False, False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230CursorRestoreTest);

end.
