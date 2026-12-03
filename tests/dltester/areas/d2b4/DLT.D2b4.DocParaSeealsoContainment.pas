unit DLT.D2b4.DocParaSeealsoContainment;

/// <summary>No managed para swallows a seealso and no fence fact line carries a backtick or marker, scanned over every .pas under src (run_doc_para_seealso_containment.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_para_seealso_containment.ps1 (6 checks -> 6 tests). Reads the repo src tree only; writes nothing. Category d2b4.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Source guard over the doc comments in src (twin of run_doc_para_seealso_containment.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocParaSeealsoContainmentTest = class
  strict private
    FFileCount: Integer;
    FViolations: TList<string>;
    FFenceViolations: TList<string>;
    class function Violations(const pLines: TArray<string>; const pFile: string): TArray<string>; static;
    class function FenceViolations(const pLines: TArray<string>; const pFile: string): TArray<string>; static;
  public
    /// <summary>Scans the src tree once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the collected findings.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>found .pas files to scan (guard is not vacuous).</summary>
    [Test] procedure FoundFiles;
    /// <summary>no seealso is swallowed inside a para.</summary>
    [Test] procedure NoSwallowedSeealso;
    /// <summary>no fact line inside a fence carries a backtick or a marker.</summary>
    [Test] procedure NoJunkFactLine;
    /// <summary>POSITIVE CONTROL: the swallowed shape IS detected.</summary>
    [Test] procedure ControlSwallowedDetected;
    /// <summary>POSITIVE CONTROL: sibling layout and a brace comment are NOT flagged.</summary>
    [Test] procedure ControlGoodNotFlagged;
    /// <summary>POSITIVE CONTROL: a junk fact line inside a fence IS detected.</summary>
    [Test] procedure ControlJunkFenceDetected;
    /// <summary>POSITIVE CONTROL: clean facts and label text outside a fence are NOT flagged.</summary>
    [Test] procedure ControlGoodFenceNotFlagged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  FENCE_HITS = 3;

class function TDLD2b4DocParaSeealsoContainmentTest.Violations(const pLines: TArray<string>; const pFile: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var L: string:= pLines[I];
    if not L.TrimLeft.StartsWith('///') then Continue;
    var P: Integer:= L.IndexOf('<para>');
    if P < 0 then Continue;
    var See: Integer:= L.IndexOf('<seealso', P);
    if See < 0 then Continue;
    var Close: Integer:= L.IndexOf('</para>', P);
    if (Close < 0) or (See < Close) then
      Result:= Result + [pFile + ':' + IntToStr(I + 1)];
  end;
end;

class function TDLD2b4DocParaSeealsoContainmentTest.FenceViolations(const pLines: TArray<string>; const pFile: string): TArray<string>;
begin
  Result:= nil;
  var InFence: Boolean:= False;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var L: string:= pLines[I];
    if TRegEx.IsMatch(L, '///.*drag-lint:auto BEGIN', [roIgnoreCase]) then
    begin
      InFence:= True;
      Continue;
    end;
    var IsEnd: Boolean:= TRegEx.IsMatch(L, '///.*drag-lint:auto END', [roIgnoreCase]);
    var Hit: Boolean:= False;
    if InFence and L.TrimLeft.StartsWith('///') then
    begin
      var Text: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s*', ''), '^<para>', '');
      if TRegEx.IsMatch(Text, '^(Called from|Used by|Used in units):', [roIgnoreCase]) then
        Hit:= Text.Contains('`') or Text.Contains('<!--');
    end;
    if Hit then
      Result:= Result + [pFile + ':' + IntToStr(I + 1)];
    if IsEnd then InFence:= False;
  end;
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.SetupFixture;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories);
  FViolations:= TList<string>.Create;
  FFenceViolations:= TList<string>.Create;
  FFileCount:= Length(Files);
  for var F: string in Files do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ANSI);
    FViolations.AddRange(Violations(Lines, F));
    FFenceViolations.AddRange(FenceViolations(Lines, F));
  end;
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.TearDownFixture;
begin
  FViolations.Free;
  FFenceViolations.Free;
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.FoundFiles;
begin
  Assert.IsTrue(FFileCount > 0, 'no .pas files found under src');
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.NoSwallowedSeealso;
begin
  Assert.IsTrue(FViolations.Count = 0, string.Join(' ', FViolations.ToArray));
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.NoJunkFactLine;
begin
  Assert.IsTrue(FFenceViolations.Count = 0, string.Join(' ', FFenceViolations.ToArray));
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.ControlSwallowedDetected;
begin
  var Bad: TArray<string>:= ['  /// <para>Used in units: X, X <seealso cref="A"/> <seealso cref="B"/></para>'];
  Assert.AreEqual(1, Integer(Length(Violations(Bad, 'synthetic'))), 'swallowed shape not detected');
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.ControlGoodNotFlagged;
begin
  var Good: TArray<string>:= [
    '  /// <para>Used in units: X</para>',
    '  /// <seealso cref="A"/>',
    '  /// <seealso cref="B"/>',
    '  { <para>Covered by: X <seealso/></para> -- a comment DESCRIBING the bug }'];
  Assert.AreEqual(0, Integer(Length(Violations(Good, 'synthetic'))), 'good layout flagged');
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.ControlJunkFenceDetected;
begin
  var Bad: TArray<string>:= [
    '  /// <!-- drag-lint:auto BEGIN -->',
    '  /// Used by: `',
    '  /// <para>Called from: A.B.Foo (A.B.pas), `</para>',
    '  /// Used in units: X <!-- drag-lint:auto END -->',
    '  /// <!-- drag-lint:auto END -->'];
  var N: Integer:= Length(FenceViolations(Bad, 'synthetic'));
  Assert.AreEqual(FENCE_HITS, N, 'got ' + IntToStr(N) + ' of 3');
end;

procedure TDLD2b4DocParaSeealsoContainmentTest.ControlGoodFenceNotFlagged;
begin
  var Good: TArray<string>:= [
    '  /// <!-- drag-lint:auto BEGIN -->',
    '  /// <para>Called from: A.B.Foo (A.B.pas)</para>',
    '  /// <para>Used in units: A.B</para>',
    '  /// <!-- drag-lint:auto END -->',
    '  /// <para>Prose that mentions `Used by:` AFTER the fence is the human''s.</para>',
    '      /// Used by: ` -- quoted inside a brace comment, no fence around it'];
  Assert.AreEqual(0, Integer(Length(FenceViolations(Good, 'synthetic'))), 'good fence flagged');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocParaSeealsoContainmentTest);

end.
