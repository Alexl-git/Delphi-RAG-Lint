unit DLT.D2b4.DocParaWrappingGuard;

/// <summary>Every prose fact line of a managed block is para-wrapped; seealso and author lines are not (run_doc_para_wrapping_guard.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_para_wrapping_guard.ps1 (8 checks -> 8 tests). Category d2b4.
/// SKIP-ONLY: ControlSeealsoNotWrapped passes with SKIP when the fixture emits no seealso (as the runner only prints a NOTE).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Fact lines in a managed block are para-wrapped (twin of run_doc_para_wrapping_guard.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocParaWrappingGuardTest = class
  strict private
    FFx: TD4Fx;
    FIdxExit: Integer;
    FSpans: Integer;
    FBody: TArray<string>;
    FOutside: TArray<string>;
  public
    /// <summary>Applies document and collects the managed block lines.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>managed blocks were written.</summary>
    [Test] procedure BlocksWritten;
    /// <summary>the managed blocks have fact lines.</summary>
    [Test] procedure BlocksHaveFacts;
    /// <summary>every prose fact line is para-wrapped.</summary>
    [Test] procedure EveryFactWrapped;
    /// <summary>the block carries a Called from: fact.</summary>
    [Test] procedure HasCalledFrom;
    /// <summary>and that fact is wrapped.</summary>
    [Test] procedure CalledFromWrapped;
    /// <summary>CONTROL: seealso is NOT wrapped in para.</summary>
    [Test] procedure ControlSeealsoNotWrapped;
    /// <summary>CONTROL: nothing outside the managed span was wrapped.</summary>
    [Test] procedure ControlOutsideNotWrapped;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b4DocParaWrappingGuardTest.SetupFixture;
begin
  FFx:= TD4.Stage('parawrap', 'uPara', [
    'unit uPara;', '', 'interface', '', 'type', '  TThing = class', '  private', '    FCount: Integer;', '  public',
    '    procedure Bump;', '    function  Total: Integer;', '  end;', '', 'procedure Driver;', '', 'implementation', '',
    'procedure TThing.Bump;', 'begin', '  FCount := FCount + 1;', 'end;', '', 'function TThing.Total: Integer;',
    'begin', '  Result := FCount;', 'end;', '', 'procedure Driver;', 'var', '  T: TThing;', 'begin',
    '  T := TThing.Create;', '  T.Bump;', 'end;', '', 'end.']);
  FIdxExit:= TD4.Reindex(FFx);
  var Ec: Integer;
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply', '--no-backup'], Ec);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(FFx.Pas));
  var B: Integer:= -1;
  var FirstBegin: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], 'drag-lint:auto BEGIN') then
    begin
      B:= I;
      if FirstBegin < 0 then FirstBegin:= I;
    end
    else if (B >= 0) and TD1.M(Lines[I], 'drag-lint:auto END') then
    begin
      Inc(FSpans);
      for var J: Integer:= B + 1 to I - 1 do
        FBody:= FBody + [Lines[J]];
      B:= -1;
    end;
  for var I: Integer:= 0 to FirstBegin - 1 do
    if TD1.M(Lines[I], '^\s*///') then
      FOutside:= FOutside + [Lines[I]];
end;

procedure TDLD2b4DocParaWrappingGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocParaWrappingGuardTest.FixtureIndexed;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit');
end;

procedure TDLD2b4DocParaWrappingGuardTest.BlocksWritten;
begin
  Assert.IsTrue(FSpans > 0, 'count=' + IntToStr(FSpans));
end;

procedure TDLD2b4DocParaWrappingGuardTest.BlocksHaveFacts;
begin
  Assert.IsTrue(Length(FBody) > 0, 'count=' + IntToStr(Length(FBody)));
end;

procedure TDLD2b4DocParaWrappingGuardTest.EveryFactWrapped;
begin
  var Unwrapped: string:= '';
  for var L: string in FBody do
  begin
    var T: string:= TRegEx.Replace(L, '^\s*///\s?', '').Trim;
    if (T <> '') and not TD1.M(T, '^<para>.*</para>$') and not TD1.M(T, '^<(since|seealso)\b') then
      Unwrapped:= Unwrapped + L + ' | ';
  end;
  Assert.AreEqual('', Unwrapped, 'unwrapped');
end;

procedure TDLD2b4DocParaWrappingGuardTest.HasCalledFrom;
begin
  var N: Integer:= 0;
  for var L: string in FBody do
    if TD1.M(L, 'Called from:') then Inc(N);
  Assert.IsTrue(N >= 1, 'count=' + IntToStr(N));
end;

procedure TDLD2b4DocParaWrappingGuardTest.CalledFromWrapped;
begin
  var Joined: string:= '';
  for var L: string in FBody do
    if TD1.M(L, 'Called from:') then
      Joined:= Joined + L + #10;
  Assert.IsTrue(TD1.M(Joined, '<para>Called from:.*</para>'), Joined);
end;

procedure TDLD2b4DocParaWrappingGuardTest.ControlSeealsoNotWrapped;
begin
  var Any: Boolean:= False;
  for var L: string in FBody do
    if TD1.M(L, '<seealso') then
    begin
      Any:= True;
      Assert.IsFalse(TD1.M(L, '<para>\s*<seealso'), L);
    end;
  if not Any then
    Assert.Pass('SKIP: this fixture emitted no seealso; the control cannot discriminate here');
end;

procedure TDLD2b4DocParaWrappingGuardTest.ControlOutsideNotWrapped;
begin
  for var L: string in FOutside do
    Assert.IsFalse(L.Contains('<para>'), L);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocParaWrappingGuardTest);

end.
