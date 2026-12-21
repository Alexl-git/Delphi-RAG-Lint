unit DLT.T3s7.V152XconstFix;
// positive-control: extract-constant

/// <summary>Twin of run_v152_XCONST_fix.ps1 (1.52 lane XCONST, ruling B4 part 2): the MANUAL "extract constant" fix, `lint --fix --fix-rule &lt;id&gt; --fix-line &lt;n&gt; [--col] [--name] [--apply]` on a literal flagged by magic-literal or, on demand, any literal through extract-constant: ONE named constant is declared and every occurrence of that literal token replaced, except in other const declarations and contexts of a different declared TYPE (left and listed on stderr). Cases a number + --name, b string + --col, c proposed name (preview writes nothing), d name clash REFUSED, e interface placement, f batch --fix withholds the manual fix, g catalog (rules --json).</summary>
/// <remarks>COMPLETE (1.71 PARTIALTWINS): all 36 of the runner's checks, ids = the runner's Check names. With RAD Studio the runner's real arm runs: --rsvars is the real rsvars.bat, a / b / e apply through --compile-gate (each such call holds one TT4eDcc gate slot) and a13 / b5 / e4 build the written project (TT4eDcc.MsBuild, Win64 Debug, BUILD_EXITCODE=0). Without rsvars.bat the runner's no-compiler arm runs (--no-compile-gate, a nonexistent --rsvars) and the three build tests pass as SKIP.
/// Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout and stderr merged as the runner's 2&gt;&amp;1 | Out-String); the fixture tests\fixtures\refactor\gatefix is copied per case into a scratch folder with GfUnit.pas replaced by the unit below (nothing under tests\fixtures is edited). Category t3s7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_XCONST_fix.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s7')]
  TDLT3s7V152XconstFixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1XconstCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Hash,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

const
  UNIT_TEXT =
    'unit GfUnit;'#10#10'interface'#10#10'procedure RunAll;'#10'procedure Take(A: Integer = 4242);'#10#10'implementation'#10#10'uses'#10'  System.SysUtils;'#10#10 +
    'const'#10'  cOther = 5000;'#10#10'var'#10'  Count: Integer;'#10'  Ratio: Double;'#10'  Wide : Word;'#10'  Title: string;'#10#10 +
    'procedure Take(A: Integer);'#10'begin'#10'  Count:= A + 4242; { xc-iface }'#10'end;'#10#10 +
    'procedure RunAll;'#10'begin'#10'  Count:= 5000; { xc-num }'#10'  if Count > 5000 then Count:= 0; { xc-num2 }'#10'  Ratio:= 5000; { xc-double }'#10'  Wide:= 7;'#10 +
    '  case Wide of'#10'    5000: Count:= 1; { xc-word }'#10'  end;'#10'  Title:= ''hello big world''; { xc-str }'#10'  if Title = ''hello big world'' then Writeln(Title);'#10 +
    '  Writeln(''hello big world'' + ''x'');'#10'  Writeln(Count, Ratio, cOther);'#10'  Take;'#10'end;'#10#10'end.'#10;

type
  /// <summary>One case folder: project, DB and unit paths.</summary>
  TCase = record
    Dir: string;
    Db: string;
    Proj: string;
    UnitPath: string;
  end;

/// <summary>Copies the gatefix fixture, writes GfUnit.pas and indexes the project with --library-db none (the runner's New-Case).</summary>
function NewCase(pFx: TC4Fx; const pTag: string): TCase;
begin
  Result.Dir:= pFx.P(pTag);
  pFx.CopyFixture('tests\fixtures\refactor\gatefix', pTag);
  Result.UnitPath:= TPath.Combine(Result.Dir, 'GfUnit.pas');
  pFx.Put(pTag + '\GfUnit.pas', UNIT_TEXT);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'GfDemo.dproj');
  var R: Integer:= TT3.Go(pFx, ['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none']).ExitCode;
  if R <> 0 then
    raise EInvalidOperation.CreateFmt('index %s exit %d', [pTag, R]);
end;

/// <summary>1-based line of the first unit line holding the marker.</summary>
function LineNo(const pMarker: string): Integer;
begin
  Result:= TT3.LineOfText(UNIT_TEXT.Replace(#10, #13#10), pMarker);
end;

/// <summary>The runner's Fix: `lint --in ... --fix-rule ... --fix-line ...` with --rsvars (the real rsvars.bat when RAD Studio is installed, else the runner's path that does not exist); exit code and merged output. A call with --compile-gate compiles, so it holds one dcc gate slot.</summary>
function Fix(pFx: TC4Fx; const pC: TCase; const pRule: string; pLine: Integer; const pExtra: array of string; out pOut: string): Integer;
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', pRule, '--fix', '--fix-rule', pRule, '--fix-line', IntToStr(pLine), '--no-backup', '--rsvars', (if TT4eDcc.Available then T4E_RSVARS else pFx.P('nonexistent\rsvars.bat'))];
  var Compiles: Boolean:= False;
  for var X: string in pExtra do
  begin
    A:= A + [X];
    Compiles:= Compiles or (X = '--compile-gate');
  end;
  var R: TDLProcResult:= (if Compiles then TT4eDcc.GatedRun(TT3.Exe, A, pFx.Work) else TT3.Go(pFx, A));
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

/// <summary>The runner's Build: msbuild of the case's GfDemo.dproj (Win64 Debug) under the dcc gate; true when it exits 0.</summary>
function BuildOk(const pC: TCase): Boolean;
begin
  Result:= C4Rx(TT4eDcc.MsBuild(pC.Proj, 'Debug', 'Win64').Both, 'BUILD_EXITCODE=0');
end;

function FileHash(const pPath: string): string;
begin
  Result:= THashSHA1.GetHashStringFromFile(pPath);
end;

/// <summary>The first line of the file holding the marker, trimmed; empty when none (the runner's MarkLine).</summary>
function MarkLine(const pPath, pMarker: string): string;
begin
  Result:= '';
  for var L: string in TFile.ReadAllLines(pPath) do
    if L.Contains(pMarker) then
      Exit(Trim(L));
end;

/// <summary>Occurrences of a plain string in the file (the runner's CountOf).</summary>
function CountOf(const pPath, pText: string): Integer;
begin
  Result:= C4Occ(TFile.ReadAllText(pPath), pText);
end;

/// <summary>PowerShell -like 'prefix*': case-insensitive prefix match.</summary>
function LikePrefix(const pText, pPrefix: string): Boolean;
begin
  Result:= pText.StartsWith(pPrefix, True);
end;

/// <summary>0-based index of the line equal to pText; -1 when none (the runner's [array]::IndexOf).</summary>
function IndexOfLine(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I] = pText then
      Exit(I);
end;

/// <summary>0-based index of the LAST line matching the pattern (the runner's loop that keeps overwriting); -1 when none.</summary>
function LastLineMatching(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if C4Rx(pLines[I], pPattern) then
      Result:= I;
end;

procedure TDLT3s7V152XconstFixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s7xconst');
  try
    var LNum: Integer:= LineNo('xc-num');
    var LDbl: Integer:= LineNo('xc-double');
    var LWord: Integer:= LineNo('xc-word');
    var LStr: Integer:= LineNo('xc-str');
    var LIface: Integer:= LineNo('xc-iface');
    var O: string;
    // with RAD Studio the runner applies through the compile gate and builds the written project; without it, --no-compile-gate and no build
    var Gate: string:= (if TT4eDcc.Available then '--compile-gate' else '--no-compile-gate');
    // a: number literal, explicit name, applied
    var A: TCase:= NewCase(Fx, 'a');
    var Code: Integer:= Fix(Fx, A, 'magic-literal', LNum, ['--name', 'cMaxCount', '--apply', '--project', A.Proj, Gate], O);
    FRec.Add('a1 exit 0', Code = 0, 'exit ' + IntToStr(Code) + ' ' + O);
    FRec.Add('a2 one const declared', CountOf(A.UnitPath, 'cMaxCount = 5000;') = 1, TFile.ReadAllText(A.UnitPath));
    FRec.Add('a3 target line uses the const', LikePrefix(MarkLine(A.UnitPath, 'xc-num }'), 'Count:= cMaxCount;'), MarkLine(A.UnitPath, 'xc-num }'));
    FRec.Add('a4 second occurrence replaced', LikePrefix(MarkLine(A.UnitPath, 'xc-num2'), 'if Count > cMaxCount then'), MarkLine(A.UnitPath, 'xc-num2'));
    FRec.Add('a5 Double context left', LikePrefix(MarkLine(A.UnitPath, 'xc-double'), 'Ratio:= 5000;'), MarkLine(A.UnitPath, 'xc-double'));
    FRec.Add('a6 Word case label left', LikePrefix(MarkLine(A.UnitPath, 'xc-word'), '5000: Count:= 1;'), MarkLine(A.UnitPath, 'xc-word'));
    FRec.Add('a7 const decl left', CountOf(A.UnitPath, 'cOther = 5000;') = 1);
    FRec.Add('a8 N replaced reported', C4Rx(O, 'cMaxCount = 5000 .*2 occurrence\(s\) replaced, 3 left'), O);
    FRec.Add('a9 Double occurrence listed', C4Rx(O, 'left .*GfUnit\.pas:' + IntToStr(LDbl) + ':\d+ .*Double'), O);
    FRec.Add('a10 Word occurrence listed', C4Rx(O, 'left .*GfUnit\.pas:' + IntToStr(LWord) + ':\d+ .*Word'), O);
    var Ls: TArray<string>:= TFile.ReadAllLines(A.UnitPath);
    var Impl: Integer:= IndexOfLine(Ls, 'implementation');
    var Decl: Integer:= LastLineMatching(Ls, '^\s*cMaxCount = 5000;');
    FRec.Add('a11 placed in the implementation', (Impl >= 0) and (Decl > Impl), 'impl=' + IntToStr(Impl) + ' decl=' + IntToStr(Decl));
    FRec.Add('a12 no gate refusal', not TRegEx.IsMatch(O, 'REFUSED'), O);
    if TT4eDcc.Available then
      FRec.Add('a13 written project builds', BuildOk(A));

    // b: string literal through the on-demand rule extract-constant, caret column given
    var B: TCase:= NewCase(Fx, 'b');
    var Col: Integer:= Pos('''', UNIT_TEXT.Replace(#10, #13#10).Split([#13#10])[LStr - 1]);
    Code:= Fix(Fx, B, 'extract-constant', LStr, ['--col', IntToStr(Col), '--name', 'sGreeting', '--apply', '--project', B.Proj, Gate], O);
    FRec.Add('b1 exit 0', Code = 0, 'exit ' + IntToStr(Code) + ' ' + O);
    FRec.Add('b2 one const declared', CountOf(B.UnitPath, 'sGreeting = ''hello big world'';') = 1, TFile.ReadAllText(B.UnitPath));
    FRec.Add('b3 every occurrence replaced', CountOf(B.UnitPath, '''hello big world''') = 1, TFile.ReadAllText(B.UnitPath));
    FRec.Add('b4 3 replaced reported', C4Rx(O, '3 occurrence\(s\) replaced'), O);
    if TT4eDcc.Available then
      FRec.Add('b5 written project builds', BuildOk(B));

    // c: no --name -- the plan proposes a name and shows it; a preview writes nothing
    var Cc: TCase:= NewCase(Fx, 'c');
    var Hc: string:= FileHash(Cc.UnitPath);
    Fix(Fx, Cc, 'magic-literal', LNum, [], O);
    FRec.Add('c1 proposal shown', C4Rx(O, 'name cCount5000 = 5000 \(proposed'), O);
    FRec.Add('c2 plan shows the const line', C4Rx(O, 'cCount5000 = 5000;'), O);
    FRec.Add('c3 preview wrote nothing', FileHash(Cc.UnitPath) = Hc);

    // d: a name that clashes with an identifier of the unit is refused
    var D: TCase:= NewCase(Fx, 'd');
    var Hd: string:= FileHash(D.UnitPath);
    Fix(Fx, D, 'magic-literal', LNum, ['--name', 'Count', '--apply'], O);
    FRec.Add('d1 clash REFUSED', C4Rx(O, 'extract-constant: REFUSED .*''Count''.*clashes'), O);
    FRec.Add('d2 bytes identical', FileHash(D.UnitPath) = Hd);

    // e: an occurrence in the interface (default parameter) puts the const in the interface
    var E: TCase:= NewCase(Fx, 'e');
    Code:= Fix(Fx, E, 'magic-literal', LIface, ['--name', 'cDefaultTake', '--apply', '--project', E.Proj, Gate], O);
    FRec.Add('e1 exit 0', Code = 0, 'exit ' + IntToStr(Code) + ' ' + O);
    Ls:= TFile.ReadAllLines(E.UnitPath);
    var Iface: Integer:= IndexOfLine(Ls, 'interface');
    Impl:= IndexOfLine(Ls, 'implementation');
    Decl:= LastLineMatching(Ls, '^\s*cDefaultTake = 4242;');
    FRec.Add('e2 placed in the interface', (Decl > Iface) and (Decl < Impl), 'iface=' + IntToStr(Iface) + ' decl=' + IntToStr(Decl) + ' impl=' + IntToStr(Impl));
    FRec.Add('e3 default parameter replaced', CountOf(E.UnitPath, 'A: Integer = cDefaultTake') = 1, TFile.ReadAllText(E.UnitPath));
    if TT4eDcc.Available then
      FRec.Add('e4 written project builds', BuildOk(E));

    // f: manual only -- a batch --fix (no --fix-rule) leaves the file alone and says why
    var F: TCase:= NewCase(Fx, 'f');
    var R: string:= TT3.Go(Fx, ['lint', '--in', F.UnitPath, '--db', F.Db, '--enable', 'magic-literal', '--fix', '--apply', '--no-backup', '--no-compile-gate']).Both;
    FRec.Add('f1 batch withholds the manual fix', C4Rx(R, 'manual only fix.*magic-literal'), R);
    FRec.Add('f2 batch wrote no constant', CountOf(F.UnitPath, 'cCount5000') = 0);

    // g: catalog
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Xc: TJSONObject:= nil;
      var Ctl: TJSONObject:= nil;
      var Rows: TArray<TJSONObject>:= C4Objs(J, 'rules');
      for var Row: TJSONObject in Rows do
      begin
        if C4Str(Row, 'id') = 'extract-constant' then
          Xc:= Row;
        if C4Str(Row, 'id') = 'address-of-local-returned' then
          Ctl:= Row;
      end;
      FRec.Add('g1 extract-constant declared', Xc <> nil);
      FRec.Add('g2 extract-constant OFF by default', (Xc <> nil) and (not C4IsTrue(Xc, 'default_enabled')));
      for var Id: string in ['extract-constant', 'magic-literal', 'large-magic-number', 'case-magic-numbers'] do
      begin
        var Row: TJSONObject:= nil;
        for var X: TJSONObject in Rows do
          if C4Str(X, 'id') = Id then
            Row:= X;
        FRec.Add('g3 ' + Id + ' fixable + manual only', (Row <> nil) and C4IsTrue(Row, 'fixable') and C4IsTrue(Row, 'fix_manual_only'), (if Row = nil then '' else Row.ToJSON));
      end;
      // g4 positive control for g3: a rule without this fix is not reported fixable
      FRec.Add('g4 control: unrelated rule not manual only', (Ctl <> nil) and (not C4IsTrue(Ctl, 'fix_manual_only')));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s7V152XconstFixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s7V152XconstFixTest.T1XconstCheck(const pId: string);
begin
  if pId.EndsWith('written project builds') and not TT4eDcc.Available then
    Assert.Pass('SKIP: RAD Studio not installed (no ' + T4E_RSVARS + '); the runner skips the build there');
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1XconstCheck', [
    'a1 exit 0', 'a2 one const declared', 'a3 target line uses the const', 'a4 second occurrence replaced', 'a5 Double context left', 'a6 Word case label left',
    'a7 const decl left', 'a8 N replaced reported', 'a9 Double occurrence listed', 'a10 Word occurrence listed', 'a11 placed in the implementation', 'a12 no gate refusal', 'a13 written project builds',
    'b1 exit 0', 'b2 one const declared', 'b3 every occurrence replaced', 'b4 3 replaced reported', 'b5 written project builds', 'c1 proposal shown', 'c2 plan shows the const line', 'c3 preview wrote nothing',
    'd1 clash REFUSED', 'd2 bytes identical', 'e1 exit 0', 'e2 placed in the interface', 'e3 default parameter replaced', 'e4 written project builds', 'f1 batch withholds the manual fix',
    'f2 batch wrote no constant', 'g1 extract-constant declared', 'g2 extract-constant OFF by default', 'g3 extract-constant fixable + manual only',
    'g3 magic-literal fixable + manual only', 'g3 large-magic-number fixable + manual only', 'g3 case-magic-numbers fixable + manual only',
    'g4 control: unrelated rule not manual only']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s7V152XconstFixTest);

end.
