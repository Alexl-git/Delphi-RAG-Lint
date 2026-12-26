unit DLT.T3s3.Noui;

/// <summary>Twin of run_v164_NOUI.ps1. 1.64 lane NOUI (PLAN-RULES-165 D1): form-no-ui-path (project-wide, warning, OFF by default since 2.8, lint-all only) on tests\fixtures\v164\noui: a form of the program that no menu / click path from the main form reaches. The three `// FIRE` forms (orphan, orphan opened only by the orphan, named only as a type) fire, every CONTROL form (root, menu item, popupForms entry, TFormClass array, FindClass by name, Spring4D registration, timer, splash) stays silent; the positive controls are the popupForms exclusion, a `library` .dpr and --disable; a lint-all leaves the index byte-identical.</summary>
/// <remarks>Same 15 checks as the runner (catalog 2, three FIRE lines + fires x3 + silent + plain + disable, popup x2, library, read-only x3 -> 15 tests). Four scratch copies of the fixture (a, b, c, d) are indexed; the popupForms file is removed from b and the .dpr of c is turned into a library AFTER indexing, as the runner does; every lint-all / rules call is a SPAWNED engine. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_NOUI.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3NouiTest = class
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
    procedure T1NouiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s3.Common,
  System.IOUtils,
  System.DateUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.TwinKit;

const
  Rule = 'form-no-ui-path';

/// <summary>The runner's Get-Found: the keys of `lint-all --db --project [extra]` that belong to the rule.</summary>
function Hits(pFx: TC4Fx; const pCopy: TT3Idx; const pExtra: array of string): TArray<string>;
begin
  Result:= nil;
  var A: TArray<string>:= ['--db', pCopy.Db, '--project', pCopy.Dir + '\NoUiApp.dproj'];
  for var S: string in pExtra do
    A:= A + [S];
  for var K: string in TT3s3.Found(pFx, A) do
    if K.EndsWith(' ' + Rule, True) then
      Result:= Result + [K];
end;

/// <summary>The runner's Same: equal counts and every item of A in B.</summary>
function Same(const pA, pB: TArray<string>): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and (Length(TTwinKit.Minus(pA, pB)) = 0);
end;

procedure TDLT3s3NouiTest.SetupFixture;
begin
  // positive-control: form-no-ui-path
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3noui');
  try
    const FxRel = 'tests\fixtures\v164\noui';
    const PopupLine = 'uPopupN.pas:9 ' + Rule;
    // CATALOG
    var N: Integer;
    var Cat, Sev, Enabled, Raw: string;
    TT3s3.CatalogRow(Fx, Rule, N, Cat, Sev, Enabled, Raw);
    FRec.Add('rules --json lists ' + Rule, N > 0, '');
    FRec.Add(Rule + ' is project-wide, warning, OFF', (N = 1) and (Cat = 'project-wide') and (Sev = 'warning') and SameText(Enabled, 'false'), '(' + Raw + ')');
    // TRIGGER / CONTROL
    var A: TT3Idx:= TT3s3.Idx(Fx, FxRel, 'a');
    var Want: TArray<string>:= TT3s3.Wanted(A.Dir, Rule);
    FRec.Add('fixture has three FIRE lines', Length(Want) = 3, '(' + IntToStr(Length(Want)) + ')');  // dl:ok magic-literal@ee74 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Got: TArray<string>:= Hits(Fx, A, ['--rule', Rule]);
    for var W: string in ['uOrphan2N.pas:9 ' + Rule, 'uOrphanN.pas:9 ' + Rule, 'uTypeOnlyN.pas:9 ' + Rule] do
      FRec.Add('fires ' + W, TTwinKit.Has(Got, W), '(got: ' + TTwinKit.Join(Got) + ')');
    FRec.Add('silent on every CONTROL form', Length(TTwinKit.Minus(Got, Want)) = 0, TTwinKit.Join(TTwinKit.Minus(Got, Want)));
    var Plain: TArray<string>;
    TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
    try
      Plain:= Hits(Fx, A, []);  // OFF since 2.8: 4 of 22 findings were right
    finally
      TDLProcess.PlainDefaults:= False;
    end;
    var Enab: TArray<string>:= Hits(Fx, A, ['--enable', Rule]);
    FRec.Add('OFF by default: a plain lint-all is silent, --enable reports the same lines', (Length(Plain) = 0) and Same(Enab, Want), '(got: ' + TTwinKit.Join(Plain) + ' / ' + TTwinKit.Join(Enab) + ')');
    var Off: TArray<string>:= Hits(Fx, A, ['--disable', Rule]);
    FRec.Add('--disable silences it', Length(Off) = 0, '(got: ' + TTwinKit.Join(Off) + ')');
    // POSITIVE CONTROLS
    var B: TT3Idx:= TT3s3.Idx(Fx, FxRel, 'b');
    TFile.Delete(B.Dir + '\_D-RAG\drag-lint-project.json');
    var GotB: TArray<string>:= Hits(Fx, B, ['--rule', Rule]);
    FRec.Add('without popupForms frmPopupN fires (the exclusion keeps it quiet)', TTwinKit.Has(GotB, PopupLine), '(got: ' + TTwinKit.Join(GotB) + ')');
    FRec.Add('without popupForms the other results are unchanged', Same(TTwinKit.Minus(GotB, [PopupLine]), Want), '(got: ' + TTwinKit.Join(GotB) + ')');
    var C: TT3Idx:= TT3s3.Idx(Fx, FxRel, 'c');
    var Dpr: string:= C.Dir + '\NoUiApp.dpr';
    TFile.WriteAllText(Dpr, TRegEx.Replace(TFile.ReadAllText(Dpr), '^program ', 'library ', [roMultiLine]), TEncoding.ASCII);
    var GotC: TArray<string>:= Hits(Fx, C, ['--rule', Rule]);
    FRec.Add('a library .dpr is silent (programs only)', Length(GotC) = 0, '(got: ' + TTwinKit.Join(GotC) + ')');
    // READ-ONLY (a lint must not write the index)
    var D: TT3Idx:= TT3s3.Idx(Fx, FxRel, 'd');
    var Md5Before: string:= THashMD5.GetHashStringFromFile(D.Db);
    var MtBefore: TDateTime:= TFile.GetLastWriteTimeUtc(D.Db);
    Sleep(1100);  // dl:ok large-magic-number@5b20, magic-literal@5b20 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var GotD: TArray<string>:= Hits(Fx, D, ['--rule', Rule]);
    FRec.Add('read-only control: the rule still fires on the copy', Length(GotD) = Length(Want), '(got: ' + TTwinKit.Join(GotD) + ')');
    FRec.Add('lint-all leaves the DB byte-identical (MD5)', THashMD5.GetHashStringFromFile(D.Db) = Md5Before, '');
    FRec.Add('lint-all leaves the DB mtime unchanged', CompareDateTime(TFile.GetLastWriteTimeUtc(D.Db), MtBefore) = 0, '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3NouiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3NouiTest.T1NouiCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: form-no-ui-path

initialization
  TC4Registry.Add('T1NouiCheck', ['rules --json lists form-no-ui-path', 'form-no-ui-path is project-wide, warning, OFF', 'fixture has three FIRE lines',
    'fires uOrphan2N.pas:9 form-no-ui-path', 'fires uOrphanN.pas:9 form-no-ui-path', 'fires uTypeOnlyN.pas:9 form-no-ui-path',
    'silent on every CONTROL form', 'OFF by default: a plain lint-all is silent, --enable reports the same lines', '--disable silences it',
    'without popupForms frmPopupN fires (the exclusion keeps it quiet)', 'without popupForms the other results are unchanged',
    'a library .dpr is silent (programs only)', 'read-only control: the rule still fires on the copy', 'lint-all leaves the DB byte-identical (MD5)',
    'lint-all leaves the DB mtime unchanged']);
  TDUnitX.RegisterTestFixture(TDLT3s3NouiTest);

end.