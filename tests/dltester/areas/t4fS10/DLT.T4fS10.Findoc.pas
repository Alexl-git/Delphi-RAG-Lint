unit DLT.T4fS10.Findoc;

/// <summary>Twin of run_v152_FINDOC.ps1: the DOCAPPLY (1.51.1) FOUND list. `document-all` and `document --unit` honour the index's ownRoots (a vendored unit outside them is not written, the skip names the root and the reason, --document-third-party opens both, `document --project` already skipped it), `document --project --json` stdout is ONE JSON document even when the DOCU5 tamper rescan fires (the WARN is on stderr), and the --qname D-2 stale-anchor retry reindexes in-process and writes facts equal to a plain index.</summary>
/// <remarks>15 checks as the runner (1:1), run once in SetupFixture. The fixture (app + vendor + ownRoots project json) is written and indexed into a scratch folder by the spawned private engine; the DOCU5 tamper swaps two lines and restores the file mtime. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FINDOC.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10FindocTest = class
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
    procedure T1FindocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

type
  TFx = record
    App: string;
    Db: string;
    Proj: string;
    Vendor: string;
    Own: string;
  end;

function MakeFixture(const pRoot: string): TFx;
begin
  Result.App:= TPath.Combine(pRoot, 'app');
  var Vendor: string:= TPath.Combine(pRoot, 'vendor');
  TDirectory.CreateDirectory(TPath.Combine(Result.App, '_D-RAG'));
  TDirectory.CreateDirectory(Vendor);
  Result.Vendor:= TPath.Combine(Vendor, 'uVendor.pas');
  Result.Own:= TPath.Combine(Result.App, 'uApp.pas');
  Result.Proj:= TPath.Combine(Result.App, 'App.dpr');
  Result.Db:= TT4fDb.Guard(TPath.Combine(Result.App, '_D-RAG\App.sqlite'));
  TT4S10.PutAscii(Result.Vendor, ['unit uVendor;', 'interface', 'function VendorLen(const AName: string): Integer;', 'implementation',
    'function VendorLen(const AName: string): Integer;', 'begin', '  if AName = '''' then Result := 0 else Result := Length(AName);', 'end;', 'end.']);
  TT4S10.PutAscii(Result.Own, ['unit uApp;', 'interface', '/// <summary>Checks a number.</summary>', 'procedure CheckN(const N: Integer);',
    '/// <summary>Runs the app.</summary>', 'function AppDo(const AName: string): Integer;', 'implementation', 'uses System.SysUtils, uVendor;',
    'procedure CheckN(const N: Integer);', 'begin', '  if N > 100 then raise EArgumentException.Create(''too big'');', 'end;',
    'function AppDo(const AName: string): Integer;', 'begin', '  Result := VendorLen(AName);', '  CheckN(Result);', 'end;', 'end.']);
  TT4S10.PutAscii(Result.Proj, ['program App;', 'uses', '  uApp in ''uApp.pas'',', '  uVendor in ''..\vendor\uVendor.pas'';', 'begin', '  Writeln(AppDo(''x''));', 'end.']);
  TT4S10.PutAscii(TPath.Combine(Result.App, '_D-RAG\drag-lint-project.json'), ['{ "ownRoots": ["."] }']);
  TT4S10.Eng(['index', '--project', Result.Proj, '--db', Result.Db], pRoot);
end;

function RunDoc(const pFx: TFx; const pDocArgs: array of string): string;
begin
  var A: TArray<string>:= [];
  for var S: string in pDocArgs do A:= A + [S];
  A:= A + ['--db', pFx.Db, '--apply', '--no-backup'];
  Result:= TT4S10.Eng(A, pFx.App).Both;
end;

function HasEngine(const pPath: string): Boolean;
begin
  Result:= ContainsText(TFile.ReadAllText(pPath), 'drag-lint:auto');
end;

function LineMatching(const pText, pPattern: string; pMax: Integer): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if (N < pMax) and TRegEx.IsMatch(L, pPattern) then
    begin
      Result:= Result + (if N = 0 then '' else ' | ') + L;
      Inc(N);
    end;
end;

function Cyclo(const pFx: TFx): string;
begin
  Result:= '';
  var Q: string:= 'select s.name, sf.cyclomatic from symbol_facts sf join symbols s on s.id = sf.symbol_id join files f on f.id = s.file_id ' +
    'where f.path like ''%uApp.pas'' and s.name in (''CheckN'',''AppDo'') order by s.name';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TT4S10.Eng(['sql', '--query', Q, '--db', pFx.Db, '--json'], pFx.App).StdOut);
  try
    var Rows: TJSONArray:= nil;
    if J is TJSONObject then Rows:= TJSONObject(J).GetValue('rows') as TJSONArray;
    if Rows <> nil then
      for var R: TJSONValue in Rows do
        Result:= Result + (if Result = '' then '' else ',') + TJSONArray(R).Items[0].Value + '=' + TJSONArray(R).Items[1].Value;
  finally
    J.Free;
  end;
end;

procedure TDLT4fS10FindocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx0: TC4Fx:= TC4Fx.Create('t4fS10-findoc');
  try
    // ITEM 3: document-all / --unit honour ownRoots
    var Fx: TFx:= MakeFixture(Fx0.P('own'));
    var Q: string:= TT4S10.Eng(['query', '--name', 'VendorLen', '--db', Fx.Db], Fx.App).Both;
    FRec.Add('setup: uVendor is indexed (excluding it is a real decision)', ContainsText(Q, 'VendorLen'));
    var VBefore: string:= TFile.ReadAllText(Fx.Vendor);

    var O0: string:= RunDoc(Fx, ['document', '--project', Fx.Proj]);
    FRec.Add('OWN-CTRL document --project skips the vendored unit', TFile.ReadAllText(Fx.Vendor) = VBefore, LineMatching(O0, 'third-party', 1));

    var O1: string:= RunDoc(Fx, ['document-all']);
    FRec.Add('OWN-ALL document-all leaves the vendored unit byte-identical', TFile.ReadAllText(Fx.Vendor) = VBefore, LineMatching(O1, 'third-party|^doc: \d', 2));
    FRec.Add('OWN-ALL document-all names the skipped root', ContainsText(O1, 'skipped third-party root'));
    FRec.Add('OWN-CTRL document-all still documents the own unit', HasEngine(Fx.Own));

    TFile.WriteAllText(Fx.Vendor, VBefore, TEncoding.ASCII);
    var O2: string:= RunDoc(Fx, ['document', '--unit', Fx.Vendor]);
    FRec.Add('OWN-UNIT document --unit leaves the vendored unit byte-identical', TFile.ReadAllText(Fx.Vendor) = VBefore, LineMatching(O2, 'third-party|^doc: \d', 2));
    FRec.Add('OWN-UNIT names why', ContainsText(O2, 'third-party'));

    TFile.WriteAllText(Fx.Vendor, VBefore, TEncoding.ASCII);
    RunDoc(Fx, ['document', '--unit', Fx.Vendor, '--document-third-party']);
    FRec.Add('OWN-HATCH --unit --document-third-party writes the vendored unit', HasEngine(Fx.Vendor));
    TFile.WriteAllText(Fx.Vendor, VBefore, TEncoding.ASCII);
    TT4S10.Eng(['index', '--project', Fx.Proj, '--db', Fx.Db], Fx0.Work);
    RunDoc(Fx, ['document-all', '--document-third-party']);
    FRec.Add('OWN-HATCH document-all --document-third-party writes the vendored unit', HasEngine(Fx.Vendor));

    // ITEM 4: document --project --json stdout is pure on a tamper rescan
    Fx:= MakeFixture(Fx0.P('json'));
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.Own);
    var Stamp: TDateTime:= TFile.GetLastWriteTimeUtc(Fx.Own);
    var I: Integer:= -1;
    for var K: Integer:= 0 to High(Lines) do
      if Lines[K] = 'procedure CheckN(const N: Integer);' then
      begin
        I:= K;
        Break;
      end;
    var T: string:= Lines[I];
    Lines[I]:= Lines[I - 1];
    Lines[I - 1]:= T;
    TT4S10.PutAscii(Fx.Own, Lines);
    TFile.SetLastWriteTimeUtc(Fx.Own, Stamp);
    var Jr: TDLProcResult:= TT4S10.Eng(['document', '--project', Fx.Proj, '--db', Fx.Db, '--json'], Fx.App);
    FRec.Add('JSON-CTRL the tamper rescan fired (WARN on stderr)', ContainsText(Jr.StdErr, 'disagree with the source text'));
    var Body: string:= Jr.StdOut.Trim;
    var Parsed: TJSONValue:= nil;
    if (Body <> '') and (CharInSet(Body[1], ['{', '['])) and (CharInSet(Body[Length(Body)], ['}', ']'])) then Parsed:= TJSONObject.ParseJSONValue(Body);
    try
      FRec.Add('JSON-PURE stdout parses as ONE JSON document', Parsed <> nil, 'non-JSON index lines on stdout: ' + LineMatching(Jr.StdOut, '^(stage:|Done\.|rule-cache:|Indexing|resolve:)', 3));
    finally
      Parsed.Free;
    end;

    // ITEMS 1+2: --qname in-process reindex parses the text on disk
    Fx:= MakeFixture(Fx0.P('qname'));
    var C0: string:= Cyclo(Fx);
    FRec.Add('setup: plain index computes the complexity', TRegEx.IsMatch(C0, 'CheckN=[2-9]', [roIgnoreCase]), C0);
    var Txt: string:= TFile.ReadAllText(Fx.Own);
    TFile.WriteAllText(Fx.Own, '{ shifted }'#13#10 + Txt, TEncoding.ASCII);
    var O: string:= TT4S10.Eng(['document', '--qname', 'uApp.AppDo', '--db', Fx.Db, '--apply', '--no-backup'], Fx.App).Both;
    FRec.Add('QNAME-CTRL the D-2 retry reindexed in-process', ContainsText(O, 'reindexing and retrying once'), LineMatching(O, '^doc:', 1));
    FRec.Add('QNAME-CTRL the apply wrote the unit', HasEngine(Fx.Own));
    var C1: string:= Cyclo(Fx);
    FRec.Add('QNAME facts after the in-process retry match a plain index', C1 = C0, 'before=' + C0 + ' after=' + C1);
  finally
    Fx0.Free;
  end;
end;

procedure TDLT4fS10FindocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10FindocTest.T1FindocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FindocCheck', ['setup: uVendor is indexed (excluding it is a real decision)', 'OWN-CTRL document --project skips the vendored unit',
    'OWN-ALL document-all leaves the vendored unit byte-identical', 'OWN-ALL document-all names the skipped root', 'OWN-CTRL document-all still documents the own unit',
    'OWN-UNIT document --unit leaves the vendored unit byte-identical', 'OWN-UNIT names why', 'OWN-HATCH --unit --document-third-party writes the vendored unit',
    'OWN-HATCH document-all --document-third-party writes the vendored unit', 'JSON-CTRL the tamper rescan fired (WARN on stderr)', 'JSON-PURE stdout parses as ONE JSON document',
    'setup: plain index computes the complexity', 'QNAME-CTRL the D-2 retry reindexed in-process', 'QNAME-CTRL the apply wrote the unit',
    'QNAME facts after the in-process retry match a plain index']);
  TDUnitX.RegisterTestFixture(TDLT4fS10FindocTest);

end.
