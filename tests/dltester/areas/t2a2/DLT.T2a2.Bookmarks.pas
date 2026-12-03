unit DLT.T2a2.Bookmarks;

/// <summary>`bookmarks`: the read-only list/find verb over `// dl:bk&lt;N&gt;` and `// dl:bk:&lt;CODE&gt; -- reason` anchors.
/// Only the first token of a line comment counts (no string literal, brace or star-paren comment, mid-prose, malformed
/// tag); --name finds by code (case-insensitive for tagged), exit 3 on no hit, 2 on a missing path, 1 without --in.</summary>
/// <remarks>Twin of tests\autotest\run_bookmarks.ps1 (12 checks -> 12 tests, same expectations). Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bookmarks.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BookmarksTest = class
  strict private
    FWork: string;
    FSrc: string;
    FListExit: Integer;
    FRowCount: Integer;
    FRaw: string;
    FLines: string;
    FKinds: string;
    FCode1: string;
    FReason1: string;
    FCode2: string;
    FHash2: string;
    FFindExit: Integer;
    FFindLines: string;
    FNoHitExit: Integer;
    FMissingExit: Integer;
    FNoInExit: Integer;
    FDirScan: string;
    FUnchanged: Boolean;
  public
    /// <summary>Writes the fixture and runs every verb call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>list: exit 0.</summary>
    [Test] procedure ListExitsZero;
    /// <summary>list: exactly 4 anchors (bare array, raw shape).</summary>
    [Test] procedure ExactlyFourAnchors;
    /// <summary>line numbers 6,7,8,15.</summary>
    [Test] procedure LineNumbers;
    /// <summary>kinds user,dl,user,dl.</summary>
    [Test] procedure Kinds;
    /// <summary>tagged code + reason.</summary>
    [Test] procedure TaggedCodeAndReason;
    /// <summary>hash on numbered.</summary>
    [Test] procedure HashOnNumbered;
    /// <summary>find: tagged code is case-insensitive, one hit at line 7.</summary>
    [Test] procedure FindCaseInsensitive;
    /// <summary>find: no hit exits 3.</summary>
    [Test] procedure FindNoHitExitsThree;
    /// <summary>missing path exits 2.</summary>
    [Test] procedure MissingPathExitsTwo;
    /// <summary>no --in exits 1.</summary>
    [Test] procedure NoInExitsOne;
    /// <summary>directory scan lists text form.</summary>
    [Test] procedure DirectoryScanTextForm;
    /// <summary>read-only: file bytes unchanged.</summary>
    [Test] procedure ReadOnlyFileUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a2;

procedure TT2a2BookmarksTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2bookmarks');
  FSrc:= TPath.Combine(FWork, 'uBk.pas');
  TDLWorkDir.WriteAsciiCrlf(FSrc, TT2.Join([
    'unit uBk;',
    'interface',
    'implementation',
    'procedure A;',
    'begin',
    '  Foo; // dl:bk3',
    '  Bar; // dl:bk:A7K3QX -- check the lock order',
    '  Baz; // dl:bk12@7f3a',
    '  S := ''// dl:bk4'';',
    '  { dl:bk5 }',
    '  (* dl:bk6 *)',
    '  Qux; // see dl:bk7 below',
    '  Q2; // dl:bk:AB -- short code',
    '  Q3; // dl:bk',
    '  Q4; //dl:bk:zz9y8x7w@beef -- tagged, lower case',
    'end;',
    'end.']));
  var Run: TDLRunResult:= TDLEngine.Run(['bookmarks', '--in', FSrc, '--json'], FWork);
  FListExit:= Run.ExitCode;
  FRaw:= Run.StdOut;
  var Arr: TJSONArray:= TJSONObject.ParseJSONValue(FRaw) as TJSONArray;
  try
    FRowCount:= (if Assigned(Arr) then Arr.Count else -1);
    if FRowCount = 4 then  // dl:ok magic-literal@e85a -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
    begin
      for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
      begin
        var O: TJSONObject:= Arr.Items[I] as TJSONObject;
        FLines:= FLines + (if I > 0 then ',' else '') + O.GetValue<string>('line');
        FKinds:= FKinds + (if I > 0 then ',' else '') + O.GetValue<string>('kind');
      end;
      FCode1:= (Arr.Items[1] as TJSONObject).GetValue<string>('code');
      FReason1:= (Arr.Items[1] as TJSONObject).GetValue<string>('reason');
      FCode2:= (Arr.Items[2] as TJSONObject).GetValue<string>('code');
      FHash2:= (Arr.Items[2] as TJSONObject).GetValue<string>('hash');
    end;
  finally
    Arr.Free;
  end;
  Run:= TDLEngine.Run(['bookmarks', '--in', FSrc, '--name', 'a7k3qx', '--json'], FWork);
  FFindExit:= Run.ExitCode;
  var FindArr: TJSONArray:= TJSONObject.ParseJSONValue(Run.StdOut) as TJSONArray;
  try
    if Assigned(FindArr) then
      for var I: Integer:= 0 to FindArr.Count - 1 do
        FFindLines:= FFindLines + (if I > 0 then ',' else '') + (FindArr.Items[I] as TJSONObject).GetValue<string>('line');
  finally
    FindArr.Free;
  end;
  FNoHitExit:= TDLEngine.Run(['bookmarks', '--in', FSrc, '--name', '99'], FWork).ExitCode;
  FMissingExit:= TDLEngine.Run(['bookmarks', '--in', TPath.Combine(FWork, 'nope.pas')], FWork).ExitCode;
  FNoInExit:= TDLEngine.Run(['bookmarks'], FWork).ExitCode;
  FDirScan:= TDLEngine.Run(['bookmarks', '--in', FWork], FWork).Both;
  var Before: TBytes:= TT2.Bytes(FSrc);
  TDLEngine.Run(['bookmarks', '--in', FSrc], FWork);
  FUnchanged:= TT2.SameBytes(Before, TT2.Bytes(FSrc));
end;

procedure TT2a2BookmarksTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BookmarksTest.ListExitsZero;
begin
  Assert.AreEqual(0, FListExit, 'exit');
end;

procedure TT2a2BookmarksTest.ExactlyFourAnchors;
begin
  Assert.AreEqual(4, FRowCount, 'count; raw=' + Copy(FRaw, 1, 120));  // dl:ok large-magic-number@81bc, magic-literal@81bc -- REVIEWED 2026-12-03 DTEST2a: expected fixture value copied from the old runner check; REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
end;

procedure TT2a2BookmarksTest.LineNumbers;
begin
  Assert.AreEqual('6,7,8,15', FLines, 'lines');
end;

procedure TT2a2BookmarksTest.Kinds;
begin
  Assert.AreEqual('user,dl,user,dl', FKinds, 'kinds');
end;

procedure TT2a2BookmarksTest.TaggedCodeAndReason;
begin
  Assert.IsTrue((FCode1 = 'A7K3QX') and (FReason1 = 'check the lock order'), 'code=' + FCode1 + ' reason=' + FReason1);
end;

procedure TT2a2BookmarksTest.HashOnNumbered;
begin
  Assert.IsTrue((FCode2 = '12') and (FHash2 = '7f3a'), 'code=' + FCode2 + ' hash=' + FHash2);
end;

procedure TT2a2BookmarksTest.FindCaseInsensitive;
begin
  Assert.IsTrue((FFindExit = 0) and (FFindLines = '7'), 'exit=' + IntToStr(FFindExit) + ' lines=' + FFindLines);
end;

procedure TT2a2BookmarksTest.FindNoHitExitsThree;
begin
  Assert.AreEqual(3, FNoHitExit, 'exit');
end;

procedure TT2a2BookmarksTest.MissingPathExitsTwo;
begin
  Assert.AreEqual(2, FMissingExit, 'exit');
end;

procedure TT2a2BookmarksTest.NoInExitsOne;
begin
  Assert.AreEqual(1, FNoInExit, 'exit');
end;

procedure TT2a2BookmarksTest.DirectoryScanTextForm;
begin
  Assert.IsTrue(TT2.Rx(FDirScan, 'uBk\.pas:6\s+user\s+3'), FDirScan);
end;

procedure TT2a2BookmarksTest.ReadOnlyFileUnchanged;
begin
  Assert.IsTrue(FUnchanged, 'file bytes changed by a read-only verb');
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BookmarksTest);

end.
