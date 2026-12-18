unit DLT.T170p.ReconcileOwnLib;

/// <summary>Twin of run_reconcile_project_or_library.ps1 (T-22 owner ruling 1, 2026-10-25): every unit a project USES that is neither a project member nor in the library is listed, judged (own roots -> project unit, anything else -> third-party/library) and fixable two ways (default: add to the project; alternative: add its folder to the manifest library "include").</summary>
/// <remarks>Same 26 checks as the runner: 1a-1f the JSON judgement and the positive control, 2a-2d the text report, 3 a bad --to is refused, 4a-4g the library fix writes the manifest (backup, unmodelled keys kept, project files untouched, rescan), 5a-5b the default fix, 6a-6e lint / lint-all unit-not-in-library, 7 `index --all --dry-run` counts one library root more with an include. The fixture is built in a scratch folder (TC4Fx); every engine call passes --config and an explicit project, as the runner. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_project_or_library.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pReconcileOwnLibTest = class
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
    procedure P6ReconcileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  Ids: array[0..25] of string = (
    '1a --json parses',
    '1b uOwn is MISSING, owner=project, suggestedFix=project',
    '1c VendorUnit is MISSING, owner=third-party, suggestedFix=library',
    '1d VendorUnit carries the folder the library fix would add',
    '1e LibUnit is NOT reported (its folder is a manifest library include)',
    '1f control: WITHOUT the include, LibUnit IS reported as third-party',
    '2a the VendorUnit line is marked third-party -> library',
    '2b the uOwn line is marked project unit',
    '2c the report prints the library fix command for the third-party units',
    '2d the report prints the default fix command for the project units',
    '3 --to <bogus> exits 2',
    '4a exit 0 and applied=true',
    '4b the vendor folder is now in the Library section include',
    '4c the existing include and the unmodelled _comment survived',
    '4d a .bak of the manifest was taken and is named in backups',
    '4e edited names the manifest',
    '4f the project files were NOT touched',
    '4g rescan: VendorUnit is no longer reported, uOwn still is',
    '5a --apply (no --to) adds uOwn to the .dpr',
    '5b and to the .dproj',
    '6a lint --project reports VendorUnit',
    '6b and LibUnit (no include in this manifest)',
    '6c and NOT uOwn (ours: that is unit-not-in-dpr''s job)',
    '6d lint-all reports the same third-party units',
    '6e the finding names the library fix command',
    '7 a library include adds exactly one library root to the plan');

  DprText = 'program App;'#13#10#13#10'uses'#13#10'  uMain in ''uMain.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10;
  DprojText = '<?xml version="1.0" encoding="utf-8"?>'#13#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10'    <DCC_UnitSearchPath>..\common;..\..\vendor;..\..\libvendor</DCC_UnitSearchPath>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10'    <DCCReference Include="uMain.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;
  MainText = 'unit uMain;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  uOwn, VendorUnit, LibUnit;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  NoLibCfg = '{'#13#10'  "indexes": {'#13#10'    "sections": ['#13#10'      { "name": "Library", "source": "registry-libraries", "platforms": ["Win64"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10;

/// <summary>A unit file body as the runner writes it.</summary>
function UnitBody(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
end;

/// <summary>True when both byte arrays hold the same bytes.</summary>
function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>Parses the JSON an engine printed; nil when it is not JSON.</summary>
function ParseOut(const pText: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

/// <summary>The entries of doc.missing whose unit equals pUnit.</summary>
function MissingOf(pDoc: TJSONObject; const pUnit: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var A: TJSONValue:= (if pDoc = nil then nil else pDoc.GetValue('missing'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('unit', '') = pUnit) then
        Result:= Result + [TJSONObject(E)];
end;

/// <summary>The unit names listed in doc.missing, for a Detail text.</summary>
function MissingNames(pDoc: TJSONObject): string;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    var A: TJSONValue:= (if pDoc = nil then nil else pDoc.GetValue('missing'));
    if A is TJSONArray then
      for var E: TJSONValue in TJSONArray(A) do
        Names.Add(E.GetValue<string>('unit', ''));
    Result:= string.Join(', ', Names.ToArray);
  finally
    Names.Free;
  end;
end;

/// <summary>True when the string array pArr holds pItem (case-insensitive, as PowerShell -contains).</summary>
function ArrHas(pArr: TJSONValue; const pItem: string): Boolean;
begin
  Result:= False;
  if pArr is TJSONArray then
    for var E: TJSONValue in TJSONArray(pArr) do
      if SameText(E.Value, pItem) then
        Exit(True);
end;

/// <summary>Findings text of the lines of pText that match pRx.</summary>
function LinesMatching(const pText, pRx: string): string;
begin
  var Hits: TList<string>:= TList<string>.Create;
  try
    for var L: string in pText.Replace(#13, '').Split([#10]) do
      if TRegEx.IsMatch(L, pRx) then
        Hits.Add(L);
    Result:= string.Join('', Hits.ToArray);
  finally
    Hits.Free;
  end;
end;

/// <summary>Number of library roots of the first section of an `index --all --dry-run --json` plan; -1 when unreadable.</summary>
function RootsCount(pFx: TC4Fx; const pPlan: string): Integer;
begin
  Result:= -1;
  var Doc: TJSONObject:= ParseOut(TTwinKit.Eng(pFx, ['index', '--all', '--dry-run', '--json', '--config', pPlan]).StdOut);
  try
    var S: TJSONValue:= (if Doc = nil then nil else Doc.GetValue('sections'));
    if (S is TJSONArray) and (TJSONArray(S).Count > 0) then
      Result:= TJSONArray(S).Items[0].GetValue<Integer>('rootsCount', -1);
  finally
    Doc.Free;
  end;
end;

procedure TDLT170pReconcileOwnLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170rec');
  try
    var Proj: string:= Fx.P('repo\proj');
    var Dpr: string:= TPath.Combine(Proj, 'App.dpr');
    var Dproj: string:= TPath.Combine(Proj, 'App.dproj');
    var Vendor: string:= Fx.P('vendor');
    var Libv: string:= Fx.P('libvendor');
    var Cfg: string:= Fx.P('.drag-lint.json');
    var CfgNoLib: string:= Fx.P('nolib\drag-lint.json');
    Fx.Put('repo\proj\App.dpr', DprText);
    Fx.Put('repo\proj\App.dproj', DprojText);
    Fx.Put('repo\proj\uMain.pas', MainText);
    Fx.Put('repo\common\uOwn.pas', UnitBody('uOwn'));
    Fx.Put('vendor\VendorUnit.pas', UnitBody('VendorUnit'));
    Fx.Put('libvendor\LibUnit.pas', UnitBody('LibUnit'));
    Fx.Put('repo\proj\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".."] }');
    var LibJson: string:= Libv.Replace('\', '\\');
    Fx.Put('.drag-lint.json', '{'#13#10'  "_comment": "kept verbatim by the library write (SaveEdits)",'#13#10'  "indexes": {'#13#10'    "sections": ['#13#10'      { "name": "Library", "source": "registry-libraries", "platforms": ["Win64"],'#13#10'        "include": ["' + LibJson + '"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10);
    Fx.Put('nolib\drag-lint.json', NoLibCfg);

    // ---- 1 the JSON judges each MISSING unit ----
    var Raw: string:= TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--json', '--config', Cfg]).StdOut;
    var Doc: TJSONObject:= ParseOut(Raw);
    try
      FRec.Add(Ids[0], Doc <> nil, 'got: ' + Raw);
      var Own: TArray<TJSONObject>:= MissingOf(Doc, 'uOwn');
      var Ven: TArray<TJSONObject>:= MissingOf(Doc, 'VendorUnit');
      FRec.Add(Ids[1], (Length(Own) = 1) and (Own[0].GetValue<string>('owner', '') = 'project') and (Own[0].GetValue<string>('suggestedFix', '') = 'project'), Raw);
      FRec.Add(Ids[2], (Length(Ven) = 1) and (Ven[0].GetValue<string>('owner', '') = 'third-party') and (Ven[0].GetValue<string>('suggestedFix', '') = 'library'), Raw);
      FRec.Add(Ids[3], (Length(Ven) = 1) and SameText(Ven[0].GetValue<string>('folder', '').TrimRight(['\']), Vendor), Raw);
      FRec.Add(Ids[4], Length(MissingOf(Doc, 'LibUnit')) = 0, 'missing: ' + MissingNames(Doc));
    finally
      Doc.Free;
    end;
    var RawNo: string:= TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--json', '--config', CfgNoLib]).StdOut;
    var DocNo: TJSONObject:= ParseOut(RawNo);
    try
      var LibNo: TArray<TJSONObject>:= MissingOf(DocNo, 'LibUnit');
      FRec.Add(Ids[5], (Length(LibNo) = 1) and (LibNo[0].GetValue<string>('suggestedFix', '') = 'library'), 'missing: ' + MissingNames(DocNo));
    finally
      DocNo.Free;
    end;

    // ---- 2 the text report ----
    var Rt: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--config', Cfg]);
    var Txt: string:= Rt.StdOut + #10 + Rt.StdErr;
    var VenLine: string:= LinesMatching(Txt, '^\s+VendorUnit ');
    var OwnLine: string:= LinesMatching(Txt, '^\s+uOwn ');
    FRec.Add(Ids[6], TRegEx.IsMatch(VenLine, 'third-party.*library', [roIgnoreCase]), 'line: ' + VenLine);
    FRec.Add(Ids[7], TRegEx.IsMatch(OwnLine, 'project unit', [roIgnoreCase]), 'line: ' + OwnLine);
    FRec.Add(Ids[8], TRegEx.IsMatch(Txt, '--only VendorUnit --apply --to library', [roIgnoreCase]), 'report: ' + Txt);
    FRec.Add(Ids[9], TRegEx.IsMatch(Txt, '--only uOwn --apply(?! --to)', [roIgnoreCase]), 'report: ' + Txt);

    // ---- 3 a bad --to value is refused before anything is written ----
    var Bad: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--apply', '--to', 'nowhere', '--config', Cfg]);
    FRec.Add(Ids[10], Bad.ExitCode = 2, 'exit=' + Bad.ExitCode.ToString);

    // ---- 4 the ALTERNATIVE fix writes the manifest, not the project ----
    var DprBefore: TBytes:= TFile.ReadAllBytes(Dpr);
    var DprojBefore: TBytes:= TFile.ReadAllBytes(Dproj);
    var RLib: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--only', 'VendorUnit', '--apply', '--to', 'library', '--json', '--config', Cfg]);
    var DocLib: TJSONObject:= ParseOut(RLib.StdOut);
    try
      FRec.Add(Ids[11], (RLib.ExitCode = 0) and (DocLib <> nil) and DocLib.GetValue<Boolean>('applied', False), 'exit=' + RLib.ExitCode.ToString + '; got: ' + RLib.StdOut);
      var Incl: TArray<string>:= nil;
      var CfgDoc: TJSONObject:= ParseOut(TFile.ReadAllText(Cfg));
      try
        var Sec: TJSONValue:= (if CfgDoc = nil then nil else CfgDoc.FindValue('indexes.sections'));
        if Sec is TJSONArray then
          for var S: TJSONValue in TJSONArray(Sec) do
            if (S.GetValue<string>('name', '') = 'Library') and (S.GetValue<TJSONValue>('include', nil) is TJSONArray) then
                for var I: TJSONValue in TJSONArray(S.GetValue<TJSONValue>('include', nil)) do
                  Incl:= Incl + [I.Value];
        var VenCount: Integer:= 0;
        var LibCount: Integer:= 0;
        for var I: string in Incl do
        begin
          if SameText(I.TrimRight(['\']), Vendor) then
            Inc(VenCount);
          if SameText(I, Libv) then
            Inc(LibCount);
        end;
        FRec.Add(Ids[12], VenCount = 1, 'include: ' + string.Join(' | ', Incl));
        FRec.Add(Ids[13], (LibCount = 1) and (CfgDoc <> nil) and TRegEx.IsMatch(CfgDoc.GetValue<string>('_comment', ''), 'verbatim', [roIgnoreCase]), 'cfg: ' + TFile.ReadAllText(Cfg));
      finally
        CfgDoc.Free;
      end;
      FRec.Add(Ids[14], TFile.Exists(Cfg + '.bak') and (DocLib <> nil) and ArrHas(DocLib.GetValue<TJSONValue>('backups', nil), Cfg + '.bak'), 'backups missing');
      FRec.Add(Ids[15], (DocLib <> nil) and ArrHas(DocLib.GetValue<TJSONValue>('edited', nil), Cfg), 'edited missing');
    finally
      DocLib.Free;
    end;
    FRec.Add(Ids[16], SameBytes(TFile.ReadAllBytes(Dpr), DprBefore) and SameBytes(TFile.ReadAllBytes(Dproj), DprojBefore), 'dpr/dproj changed');
    var Doc2: TJSONObject:= ParseOut(TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--json', '--config', Cfg]).StdOut);
    try
      FRec.Add(Ids[17], (Length(MissingOf(Doc2, 'VendorUnit')) = 0) and (Length(MissingOf(Doc2, 'uOwn')) = 1), 'missing: ' + MissingNames(Doc2));
    finally
      Doc2.Free;
    end;

    // ---- 5 the DEFAULT fix is unchanged ----
    TTwinKit.Eng(Fx, ['reconcile-project', Dproj, '--only', 'uOwn', '--apply', '--config', Cfg]);
    FRec.Add(Ids[18], TFile.ReadAllText(Dpr).Contains('uOwn'), TFile.ReadAllText(Dpr));
    FRec.Add(Ids[19], TRegEx.IsMatch(TFile.ReadAllText(Dproj), 'uOwn\.pas'));

    // ---- 6 lint: unit-not-in-library ----
    TFile.WriteAllText(Dpr, DprText, TEncoding.ASCII);
    TFile.Copy(CfgNoLib, Cfg, True);
    var Lr: TDLRunResult:= TDLEngine.Run(['lint', '--project', Dproj, '--rule', 'unit-not-in-library'], Proj);
    var Lint: string:= Lr.StdOut + #10 + Lr.StdErr;
    TDLEngine.Run(['index', '--project', Dproj, '--db', Fx.P('app.sqlite')], Proj);
    var La: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Fx.P('app.sqlite'), '--project', Dproj, '--rule', 'unit-not-in-library'], Proj);
    var LaTxt: string:= La.StdOut + #10 + La.StdErr;
    FRec.Add(Ids[20], Lint.Contains('unit-not-in-library') and Lint.Contains('VendorUnit'), 'got: ' + Lint);
    FRec.Add(Ids[21], Lint.Contains('LibUnit'), 'got: ' + Lint);
    FRec.Add(Ids[22], not Lint.Contains('"uOwn"'), 'got: ' + Lint);
    FRec.Add(Ids[23], LaTxt.Contains('unit-not-in-library') and LaTxt.Contains('VendorUnit') and LaTxt.Contains('LibUnit') and not LaTxt.Contains('"uOwn"'), 'got: ' + LaTxt);
    FRec.Add(Ids[24], Lint.Contains('--apply --to library'), 'got: ' + Lint);

    // ---- 7 `index --all` walks a library include folder as a library root ----
    var OutJson: string:= Fx.Work.Replace('\', '\\');
    var Sect: string:= '{ "name": "Library", "source": "registry-libraries", "platforms": ["Win64"]';
    Fx.Put('plan-inc.json', '{ "indexes": { "outDir": "' + OutJson + '", "sections": [ ' + Sect + ', "include": ["' + LibJson + '"] } ] } }');
    Fx.Put('plan-no.json', '{ "indexes": { "outDir": "' + OutJson + '", "sections": [ ' + Sect + ' } ] } }');
    var RcInc: Integer:= RootsCount(Fx, Fx.P('plan-inc.json'));
    var RcNo: Integer:= RootsCount(Fx, Fx.P('plan-no.json'));
    FRec.Add(Ids[25], (RcInc >= 0) and (RcNo >= 0) and (RcInc = RcNo + 1), 'with include=' + RcInc.ToString + ' without=' + RcNo.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170pReconcileOwnLibTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pReconcileOwnLibTest.P6ReconcileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P6ReconcileCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170pReconcileOwnLibTest);

end.
