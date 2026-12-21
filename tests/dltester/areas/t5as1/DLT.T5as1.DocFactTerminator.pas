unit DLT.T5as1.DocFactTerminator;

/// <summary>Inbound fact lists (Used by / Used in units / Called from): canonical order, human prose untouched, byte-identical second apply, decayed blocks reaped, corrupted blocks self-heal, foreign entries kept, junk entries dropped (run_doc_fact_terminator.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_fact_terminator.ps1 (47 tests, one per Check). Category t5as1. The decay sanity (c25) queries refs.name_text; the runner queries refs.name, which is no column of the schema, so its count was 0 for any index (runner defect, reported).</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>Fact-terminator behaviour over the factterm project fixture (run_doc_fact_terminator.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocFactTerminatorTest = class
  strict private
    FWorks: TArray<string>;
    FRec: TT5Rec;
  public
    /// <summary>Drives the five sections once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('apply 1 exits 0 (Zed.Types.pas)', 'c01')]
    [TestCase('R1 Echo.Client.pas without a reindex is REFUSED (exit 1)', 'c02')]
    [TestCase('R1 the refusal names the changed callee file Zed.Types.pas', 'c03')]
    [TestCase('R1 the refused run wrote nothing', 'c04')]
    [TestCase('apply 1 exits 0 (Echo.Client.pas, after the reindex)', 'c05')]
    [TestCase('all five fixture blocks were written', 'c06')]
    [TestCase('C1 TRep Used by: is canonical on apply 1 (declaration before Echo.Client.Note)', 'c07')]
    [TestCase('C2 TMode Used by: is canonical on apply 1', 'c08')]
    [TestCase('C4 CONTROL: TRep Used in units: still names both units', 'c09')]
    [TestCase('C4 CONTROL: TRep Used by: still has exactly 3 entries (declaration, Note, Probe)', 'c10')]
    [TestCase('C8 CONTROL: TWide truncated list is still W1..W5 (+4 more)', 'c11')]
    [TestCase('A3 CONTROL: TInner fence still carries all four standalone seealso lines', 'c12')]
    [TestCase('A3 CONTROL: TInner Used by: still names Create, Ping and Pong', 'c13')]
    [TestCase('A3 CONTROL: TInner Used in units: line is exactly Zed.Types', 'c14')]
    [TestCase('D9 the human prose line is byte-identical after apply 1', 'c15')]
    [TestCase('D10 no fact line in Gamma''s fence contains a backtick', 'c16')]
    [TestCase('D10 Gamma''s fence Called from: names exactly the real caller', 'c17')]
    [TestCase('D11 CONTROL: Gamma''s hand-written summary survives byte-identical', 'c18')]
    [TestCase('D11 CONTROL: exactly one AUTO_BEGIN/AUTO_END pair was added to Gamma', 'c19')]
    [TestCase('A1/C3 Zed.Types.pas is BYTE-IDENTICAL after a reindexed second apply', 'c20')]
    [TestCase('A1/C3 Echo.Client.pas is BYTE-IDENTICAL after a reindexed second apply', 'c21')]
    [TestCase('A1 the second apply reports nothing to document for Zed.Types.pas', 'c22')]
    [TestCase('A2 no seealso is swallowed inside TInner''s para after apply 2', 'c23')]
    [TestCase('A2 TInner Used in units does not duplicate the unit name', 'c24')]
    [TestCase('DECAY SANITY: no ref anywhere still names TInner, TRep or TMode', 'c25')]
    [TestCase('B5 decayed NESTED type is removed', 'c26')]
    [TestCase('B5 decayed RECORD is removed', 'c27')]
    [TestCase('B6 CONTROL: decayed ENUM is removed (the reap path is alive)', 'c28')]
    [TestCase('B7 doc-drift REPORTS the phantom block on the nested type', 'c29')]
    [TestCase('B7 doc-drift calls the nested phantom block fixable', 'c30')]
    [TestCase('B7 doc-drift calls the record phantom block fixable', 'c31')]
    [TestCase('B5 after the apply, TInner''s block is GONE', 'c32')]
    [TestCase('B5 after the apply, TRep''s block is GONE', 'c33')]
    [TestCase('B6 CONTROL: after the apply, TMode''s block is GONE', 'c34')]
    [TestCase('B7 the checker agrees after the apply: no stale-block finding for TRep', 'c35')]
    [TestCase('SEED SANITY: the corrupted shape really is in the file', 'c36')]
    [TestCase('A4 doc-drift calls a corrupted block FIXABLE', 'c37')]
    [TestCase('A4 the apply REPAIRS the corrupted block', 'c38')]
    [TestCase('A4 the repaired line is exactly Used in units: Zed.Types', 'c39')]
    [TestCase('A4 the checker is quiet after the repair', 'c40')]
    [TestCase('SEED SANITY: the foreign entry really is in the file', 'c41')]
    [TestCase('B8 CONTROL: a PLAUSIBLE foreign entry is still preserved', 'c42')]
    [TestCase('B8b CONTROL: an OVERLOAD-disambiguated foreign entry survives', 'c43')]
    [TestCase('B8b CONTROL: an escaped GENERIC foreign entry survives', 'c44')]
    [TestCase('SEED SANITY: the junk line really is inside the fence', 'c45')]
    [TestCase('D12 the junk entry is DROPPED, not preserved as a foreign entry', 'c46')]
    [TestCase('D12 and the file is at a fixed point on the next apply', 'c47')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.FX,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  BT = '`';

/// <summary>The /// block directly above the first line matching a declaration pattern ('' when none), joined with LF.</summary>
function GetBlock(const pFile, pRx: string): string;
begin
  Result:= TD1.BlockAbove(TD1.Lines(TD1.Get(pFile)), pRx);
end;

/// <summary>Number of seealso tags swallowed inside a para line (the runner's Get-SwallowCount).</summary>
function SwallowCount(const pBlock: string): Integer;
begin
  Result:= 0;
  for var L: string in pBlock.Split([#10]) do
  begin
    if not L.TrimLeft.StartsWith('///') then Continue;
    var P: Integer:= L.IndexOf('<para>');
    if P < 0 then Continue;
    var Close: Integer:= L.IndexOf('</para>', P);
    var See: Integer:= L.IndexOf('<seealso', P);
    if See < 0 then Continue;
    if (Close < 0) or (See < Close) then Inc(Result, TT5.Count(L.Substring(P), '<seealso'));
  end;
end;

/// <summary>The lines between the first BEGIN and the following END marker lines of a block.</summary>
function FenceOf(const pBlock: string): string;
begin
  Result:= '';
  var B: Integer:= -1;
  var Lines: TArray<string>:= pBlock.Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
  begin
    if (B < 0) and TD1.M(Lines[I], 'drag-lint:auto BEGIN') then
    begin
      B:= I;
      Continue;
    end;
    if (B >= 0) and TD1.M(Lines[I], 'drag-lint:auto END') then
    begin
      for var J: Integer:= B + 1 to I - 1 do
        Result:= Result + (if J > B + 1 then #10 else '') + Lines[J];
      Exit;
    end;
  end;
  Result:= '';
end;

/// <summary>Replaces the file text with the regex edit (case-insensitive, the way PowerShell -replace does).</summary>
procedure EditText(const pFile, pPattern, pReplacement: string);
begin
  TFile.WriteAllText(pFile, TRegEx.Replace(TFile.ReadAllText(pFile, TEncoding.ANSI), pPattern, pReplacement, [roIgnoreCase]), TEncoding.ASCII);
end;

/// <summary>Edits the first doc line of a declaration's block that matches pLineRx: regex-replaces pFrom by pTo in it and optionally puts a line (with the same indent) before it.</summary>
/// <returns>True when a line was edited.</returns>
function EditBlockLine(const pFile, pDeclRx, pLineRx, pFrom, pTo, pBefore: string): Boolean;
begin
  Result:= False;
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.AddStrings(TFile.ReadAllLines(pFile, TEncoding.ANSI));
    var Idx: Integer:= -1;
    for var I: Integer:= 0 to Lines.Count - 1 do
      if TD1.M(Lines[I], pDeclRx) then
      begin
        Idx:= I;
        Break;
      end;
    if Idx < 0 then Exit;
    for var I: Integer:= Idx - 1 downto 0 do
    begin
      if not TRegEx.IsMatch(Lines[I], '^\s*///') then Break;
      if TD1.M(Lines[I], pLineRx) then
      begin
        var Indent: string:= TRegEx.Match(Lines[I], '^(\s*)').Groups[1].Value;
        var NewLine: string:= TRegEx.Replace(Lines[I], pFrom, pTo, [roIgnoreCase]);
        Lines[I]:= NewLine;
        if pBefore <> '' then Lines.Insert(I, Indent + pBefore);
        TFile.WriteAllText(pFile, string.Join(#13#10, Lines.ToStringArray), TEncoding.ASCII);
        Exit(True);
      end;
    end;
  finally
    Lines.Free;
  end;
end;

/// <summary>Copies every fixture file of the factterm project into a new work folder.</summary>
function NewWork(const pTag: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autodoc\fixtures\factterm')) do
    TDLWorkDir.CopyInto(F, Result);
end;

/// <summary>Project index of a work folder.</summary>
procedure Idx(const pW: string);
begin
  TD1.Spawn(['index', '--project', pW + '\factterm.dpr', '--db', pW + '\f.sqlite'], pW);
end;

/// <summary>document --unit --apply of one unit of a work folder.</summary>
function Doc(const pW, pUnit: string): TDLProcResult;
begin
  Result:= TD1.Spawn(['document', '--unit', pW + '\' + pUnit, '--db', pW + '\f.sqlite', '--apply'], pW);
end;

/// <summary>The "action" word of `document --qname --json`, or '(none)'.</summary>
function DocAction(const pW, pQ: string): string;
begin
  var M: TMatch:= TRegEx.Match(TD1.Spawn(['document', '--qname', pQ, '--db', pW + '\f.sqlite', '--json'], pW).StdOut, '"action":"([a-z]+)"');
  Result:= if M.Success then M.Groups[1].Value else '(none)';
end;

/// <summary>The doc-drift --json lines of a symbol joined with a space and trimmed.</summary>
function DriftOf(const pW, pQ: string): string;
begin
  Result:= string.Join(' ', TD1.Lines(TD1.Spawn(['doc-drift', '--qname', pQ, '--db', pW + '\f.sqlite', '--json'], pW).StdOut)).Trim;
end;

procedure TDLT5as1DocFactTerminatorTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  { section 1: apply 1 }
  var W1: string:= NewWork('t5ft1');
  FWorks:= FWorks + [W1];
  var Zed: string:= W1 + '\Zed.Types.pas';
  var Ech: string:= W1 + '\Echo.Client.pas';
  Idx(W1);
  FRec.Note('c01', Doc(W1, 'Zed.Types.pas').ExitCode = 0);
  var EchPre: TBytes:= TFile.ReadAllBytes(Ech);
  var R1: TDLProcResult:= TD1.Spawn(['document', '--unit', Ech, '--db', W1 + '\f.sqlite', '--apply'], W1);
  var R1Text: string:= TRegEx.Replace(R1.StdOut + R1.StdErr, '\s+', ' ');
  FRec.Note('c02', R1.ExitCode = 1, 'exit=' + IntToStr(R1.ExitCode));
  FRec.Note('c03', TD1.M(R1Text, 'REFUSED') and TD1.M(R1Text, 'Zed\.Types\.pas'), R1Text);
  FRec.Note('c04', TT5.BytesEqual(EchPre, Ech));
  Idx(W1);
  FRec.Note('c05', Doc(W1, 'Echo.Client.pas').ExitCode = 0);
  var BRep: string:= GetBlock(Zed, '^\s*TRep = record');
  var BMode: string:= GetBlock(Zed, '^\s*TMode = \(');
  var BWide: string:= GetBlock(Zed, '^\s*TWide = record');
  var BIn: string:= GetBlock(Zed, '^\s*TInner = record');
  var BGam: string:= GetBlock(Ech, '^\s*procedure Gamma;');
  FRec.Note('c06', (BRep <> '') and (BMode <> '') and (BWide <> '') and (BIn <> '') and (BGam <> ''));
  FRec.Note('c07', TD1.M(BRep, '<para>Used by: declaration \(Zed\.Types\.pas\), Echo\.Client\.Note \(Echo\.Client\.pas\), Zed\.Types\.Probe \(Zed\.Types\.pas\)</para>'), BRep);
  FRec.Note('c08', TD1.M(BMode, '<para>Used by: declaration \(Zed\.Types\.pas\), Echo\.Client\.Note \(Echo\.Client\.pas\), Zed\.Types\.Mode \(Zed\.Types\.pas\)</para>'), BMode);
  FRec.Note('c09', TD1.M(BRep, '<para>Used in units: Echo\.Client, Zed\.Types</para>'), BRep);
  var UsedLines: string:= '';
  for var L: string in BRep.Split([#10]) do
    if TD1.M(L, 'Used by:') then UsedLines:= UsedLines + L;  // dl:ok concat-in-loop@5dc7 -- REVIEWED 2026-12-07 DTEST5A: few lines of doc-drift output, bounded
  FRec.Note('c10', TT5.Count(UsedLines, '\(\w') = 3, UsedLines);  // dl:ok magic-literal@8651 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Note('c11', TD1.M(BWide, '<para>Used by: Echo\.Client\.W1 \(Echo\.Client\.pas\), Echo\.Client\.W2 \(Echo\.Client\.pas\), Echo\.Client\.W3 \(Echo\.Client\.pas\), Echo\.Client\.W4 \(Echo\.Client\.pas\), Echo\.Client\.W5 \(Echo\.Client\.pas\) \(\+4 more\)</para>'), BWide);
  FRec.Note('c12', TRegEx.Matches(BIn, '(?m)^\s*///\s*<seealso cref="Zed\.Types\.TOuter\.\w+"/>\s*$', [roIgnoreCase]).Count = 4, BIn);  // dl:ok magic-literal@0335 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Note('c13', TD1.M(BIn, 'Zed\.Types\.TOuter\.Create') and TD1.M(BIn, 'Zed\.Types\.TOuter\.Ping') and TD1.M(BIn, 'Zed\.Types\.TOuter\.Pong'), BIn);
  FRec.Note('c14', TD1.M(BIn, '<para>Used in units: Zed\.Types</para>'), BIn);
  var ProseWanted: string:= '/// <para>An INBOUND list (' + BT + 'Called from:' + BT + ', ' + BT + 'Used by:' + BT + ', ' + BT + 'Used in units:' + BT + ') is prose.</para>';
  var ProseLine: string:= '';
  for var L: string in BGam.Split([#10]) do
    if TD1.M(L, 'An INBOUND list') then
    begin
      ProseLine:= L;
      Break;
    end;
  FRec.Note('c15', ProseLine.Trim = ProseWanted.Trim, 'got: ' + ProseLine.Trim);
  var FenceGam: string:= FenceOf(BGam);
  var Junk: Integer:= 0;
  for var L: string in FenceGam.Split([#10]) do
    if L.Contains(BT) then Inc(Junk);
  FRec.Note('c16', Junk = 0, FenceGam);
  FRec.Note('c17', TD1.M(FenceGam, '<para>Called from: Echo\.Client\.Note \(Echo\.Client\.pas\)</para>'), FenceGam);
  FRec.Note('c18', TD1.M(BGam, '(?m)^///\s*<summary>Gamma does a thing\.</summary>\s*$'), BGam);
  FRec.Note('c19', (TT5.Count(BGam, 'drag-lint:auto BEGIN') = 1) and (TT5.Count(BGam, 'drag-lint:auto END') = 1), BGam);
  { section 2: second apply is a fixed point }
  var ZedBefore: TBytes:= TFile.ReadAllBytes(Zed);
  var EchBefore: TBytes:= TFile.ReadAllBytes(Ech);
  Idx(W1);
  var O2z: TDLProcResult:= Doc(W1, 'Zed.Types.pas');
  Doc(W1, 'Echo.Client.pas');
  FRec.Note('c20', TT5.BytesEqual(ZedBefore, Zed), 'Zed.Types.pas changed on the 2nd apply');
  FRec.Note('c21', TT5.BytesEqual(EchBefore, Ech), 'Echo.Client.pas changed on the 2nd apply');
  FRec.Note('c22', TD1.M(O2z.StdOut, 'nothing to document'), O2z.StdOut);
  var BIn2: string:= GetBlock(Zed, '^\s*TInner = record');
  FRec.Note('c23', SwallowCount(BIn2) = 0, 'swallowed=' + IntToStr(SwallowCount(BIn2)));
  FRec.Note('c24', not TD1.M(BIn2, 'Used in units: Zed\.Types, Zed\.Types'), BIn2);
  { section 3: decay }
  var W2: string:= NewWork('t5ft2');
  FWorks:= FWorks + [W2];
  var Dz: string:= W2 + '\Zed.Types.pas';
  var De: string:= W2 + '\Echo.Client.pas';
  TFile.Copy(Zed, Dz, True);
  TFile.Copy(Ech, De, True);
  EditText(Dz, 'FItems: TList<TInner>;', 'FItems: TList<Integer>;');
  EditText(Dz, 'function Pong: TInner;', 'function Pong: Integer;');
  EditText(Dz, 'FItems := TList<TInner>\.Create;', 'FItems := TList<Integer>.Create;');
  EditText(Dz, 'var'#13#10'  R: TInner;'#13#10'begin'#13#10'  R\.Verdict := 1;'#13#10'  FItems\.Add\(R\);', 'begin'#13#10'  FItems.Add(1);');
  EditText(Dz, 'function TOuter\.Pong: TInner;', 'function TOuter.Pong: Integer;');
  EditText(Dz, 'function Probe\(AMax: Integer = 3\): TRep;', 'function Probe(AMax: Integer = 3): Integer;');
  EditText(Dz, 'Result\.Verdict := AMax;', 'Result := AMax;');
  EditText(Dz, 'function Mode\(AFlag: Boolean\): TMode;', 'function Mode(AFlag: Boolean): Integer;');
  EditText(Dz, 'if AFlag then Result := mFast else Result := mSlow;', 'if AFlag then Result := 1 else Result := 0;');
  EditText(De, 'Rep: TRep;', 'Rep: Integer;');
  EditText(De, 'M: TMode;', 'M: Integer;');
  EditText(De, 'Mode\(Rep\.Verdict > 0\)', 'Mode(Rep > 0)');
  EditText(De, 'if \(M = mFast\) and \(V\.Verdict = 0\) then O\.Pong;', 'if (M = 1) and (V.Verdict = 0) then O.Pong;');
  Idx(W2);
  var RefsLeft: Integer:= 0;
  for var N: string in ['TInner', 'TRep', 'TMode'] do
  begin
    var Q: TDLSqlResult:= TFX.Sql(W2 + '\f.sqlite', W2, 'SELECT count(*) AS n FROM refs WHERE name_text=''' + N + '''');  // dl:ok sql-injection-concat@f30c -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, N is a literal from the fixture
    RefsLeft:= RefsLeft + StrToIntDef(Q.Cell(0, 'n'), 1);
  end;
  FRec.Note('c25', RefsLeft = 0, 'refs=' + IntToStr(RefsLeft));
  var AIn: string:= DocAction(W2, 'Zed.Types.TOuter.TInner');
  var ARep: string:= DocAction(W2, 'Zed.Types.TRep');
  var AMode: string:= DocAction(W2, 'Zed.Types.TMode');
  FRec.Note('c26', AIn = 'removed', 'got ' + AIn);
  FRec.Note('c27', ARep = 'removed', 'got ' + ARep);
  FRec.Note('c28', AMode = 'removed', 'got ' + AMode);
  var DIn: string:= DriftOf(W2, 'Zed.Types.TOuter.TInner');
  var DRep: string:= DriftOf(W2, 'Zed.Types.TRep');
  FRec.Note('c29', TD1.M(DIn, 'ddFactsBlockStale'), DIn);
  FRec.Note('c30', TD1.M(DIn, '"fixable":true'), DIn);
  FRec.Note('c31', TD1.M(DRep, '"fixable":true'), DRep);
  Doc(W2, 'Zed.Types.pas');
  FRec.Note('c32', not TD1.M(GetBlock(Dz, '^\s*TInner = record'), 'drag-lint:auto BEGIN'));  // dl:ok doc-orphan-block@ab0d -- REVIEWED 2026-12-07 DTEST5A: regex over fixture text, not a real doc block
  FRec.Note('c33', not TD1.M(GetBlock(Dz, '^\s*TRep = record'), 'drag-lint:auto BEGIN'));  // dl:ok doc-orphan-block@7d17 -- REVIEWED 2026-12-07 DTEST5A: regex over fixture text, not a real doc block
  FRec.Note('c34', not TD1.M(GetBlock(Dz, '^\s*TMode = \('), 'drag-lint:auto BEGIN'));
  Idx(W2);
  FRec.Note('c35', not TD1.M(DriftOf(W2, 'Zed.Types.TRep'), 'ddFactsBlockStale'));
  { section 4: self-heal of an already corrupted block }
  var W3: string:= NewWork('t5ft3');
  FWorks:= FWorks + [W3];
  var Hz: string:= W3 + '\Zed.Types.pas';
  TFile.Copy(Zed, Hz, True);
  TFile.Copy(Ech, W3 + '\Echo.Client.pas', True);
  EditText(Hz, '<para>Used in units: Zed\.Types</para>',
    '<para>Used in units: Zed.Types, Zed.Types <seealso cref="Zed.Types.TOuter.Create"/> <seealso cref="Zed.Types.TOuter.Destroy"/> <seealso cref="Zed.Types.TOuter.Ping"/> <seealso cref="Zed.Types.TOuter.Pong"/></para>');
  Idx(W3);
  FRec.Note('c36', SwallowCount(GetBlock(Hz, '^\s*TInner = record')) = 4);  // dl:ok magic-literal@0955 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  var DHeal: string:= DriftOf(W3, 'Zed.Types.TOuter.TInner');
  FRec.Note('c37', TD1.M(DHeal, '"fixable":true'), DHeal);
  Doc(W3, 'Zed.Types.pas');
  var BHeal: string:= GetBlock(Hz, '^\s*TInner = record');
  FRec.Note('c38', SwallowCount(BHeal) = 0, 'swallowed=' + IntToStr(SwallowCount(BHeal)));
  FRec.Note('c39', TD1.M(BHeal, '<para>Used in units: Zed\.Types</para>'), BHeal);
  Idx(W3);
  FRec.Note('c40', DriftOf(W3, 'Zed.Types.TOuter.TInner') = '', DriftOf(W3, 'Zed.Types.TOuter.TInner'));
  { section 5: foreign entries survive }
  var W4: string:= NewWork('t5ft4');
  FWorks:= FWorks + [W4];
  var Fz: string:= W4 + '\Zed.Types.pas';
  TFile.Copy(Zed, Fz, True);
  TFile.Copy(Ech, W4 + '\Echo.Client.pas', True);
  EditBlockLine(Fz, '^\s*TRep = record', '<para>Used by:', '</para>\s*$', ', Foreign.Unit.Bar (Foreign.Unit.pas)</para>', '');
  FRec.Note('c41', TD1.M(GetBlock(Fz, '^\s*TRep = record'), 'Foreign\.Unit\.Bar'));
  Idx(W4);
  Doc(W4, 'Zed.Types.pas');
  FRec.Note('c42', TD1.M(GetBlock(Fz, '^\s*TRep = record'), 'Foreign\.Unit\.Bar \(Foreign\.Unit\.pas\)'));
  var W4b: string:= NewWork('t5ft4b');
  FWorks:= FWorks + [W4b];
  var Fz2: string:= W4b + '\Zed.Types.pas';
  TFile.Copy(Zed, Fz2, True);
  TFile.Copy(Ech, W4b + '\Echo.Client.pas', True);
  EditBlockLine(Fz2, '^\s*TRep = record', '<para>Used by:', '</para>\s*$', ', Far.Unit.Baz/4 (Far.Unit.pas), Gen.Unit.Qux&lt;T&gt; (Gen.Unit.pas)</para>', '');
  Idx(W4b);
  Doc(W4b, 'Zed.Types.pas');
  var B4b: string:= GetBlock(Fz2, '^\s*TRep = record');
  FRec.Note('c43', TD1.M(B4b, 'Far\.Unit\.Baz/4 \(Far\.Unit\.pas\)'), B4b);
  FRec.Note('c44', TD1.M(B4b, 'Gen\.Unit\.Qux&lt;T&gt; \(Gen\.Unit\.pas\)'), B4b);
  { section 6: junk entries are dropped }
  var W5: string:= NewWork('t5ft5');
  FWorks:= FWorks + [W5];
  var Jz: string:= W5 + '\Zed.Types.pas';
  TFile.Copy(Zed, Jz, True);
  TFile.Copy(Ech, W5 + '\Echo.Client.pas', True);
  EditBlockLine(Jz, '^\s*TRep = record', '<para>Used in units:', '$^', '', '/// Used by: ' + BT);
  FRec.Note('c45', FenceOf(GetBlock(Jz, '^\s*TRep = record')).Contains(BT));
  Idx(W5);
  Doc(W5, 'Zed.Types.pas');
  FRec.Note('c46', not FenceOf(GetBlock(Jz, '^\s*TRep = record')).Contains(BT));
  var BeforeJ: TBytes:= TFile.ReadAllBytes(Jz);
  Idx(W5);
  Doc(W5, 'Zed.Types.pas');
  FRec.Note('c47', TT5.BytesEqual(BeforeJ, Jz), 'the file changed on the next apply');
end;

procedure TDLT5as1DocFactTerminatorTest.TearDownFixture;
begin
  for var W: string in FWorks do
    TDLWorkDir.Drop(W);
  FRec.Free;
end;

procedure TDLT5as1DocFactTerminatorTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocFactTerminatorTest);

end.
