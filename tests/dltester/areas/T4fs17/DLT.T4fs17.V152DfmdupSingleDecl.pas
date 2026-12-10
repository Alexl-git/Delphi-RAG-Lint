unit DLT.T4fs17.V152DfmdupSingleDecl;

/// <summary>Twin of run_v152_DFMDUP_single_decl.ps1 (lane DFMDUP, 1.52): TDfmNode / TDfmProp are declared ONCE. A source scan of src\**\*.pas (comments ignored) pins: exactly one declaration of TDfmNode, TDfmProp declared in DRagLint.V151.Dfm.Common (positive control) and in no third unit, TReemitDfmNode declared exactly once in Convert.DfmReemit, no unit uses the converter node under the old name; plus the runner's optional index cross-check (`query --name TDfmNode --exact` returns one declaration).</summary>
/// <remarks>Twin of run_v152_DFMDUP_single_decl.ps1, check for check: 5 labels in the runner's order, the scan reading the repository's real src tree with the runner's line regexes (a line comment is cut from its `//` on, as the runner's `-replace`). The runner's index check runs only when it is given -Exe and -Db; the twin has no such switch and always runs it, against a scratch DB it indexes itself from the three units that declare the names (DRagLint.V151.Dfm.Common, DRagLint.Convert.DfmReemit, DRagLint.Index.RepoCopy) with the spawned private engine. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v152_DFMDUP_single_decl.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V152DfmdupSingleDeclTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Assert of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17DfmdupCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

const
  LabNode = 'TDfmNode declared once';
  LabProp = 'TDfmProp declared once in DRagLint.V151.Dfm.Common (positive control)';
  LabReemit = 'TReemitDfmNode declared once in Convert.DfmReemit';
  LabClash = 'no converter unit uses the old TDfmNode name';
  LabIndex = 'index: query --name TDfmNode --exact = 1 declaration';
  CommonPas = 'DRagLint.V151.Dfm.Common.pas';
  ReemitPas = 'DRagLint.Convert.DfmReemit.pas';
  RepoCopyPas = 'DRagLint.Index.RepoCopy.pas';

/// <summary>The runner's `$line -replace '//.*$', ''`.</summary>
function CodeOf(const pLine: string): string;
begin
  Result:= TRegEx.Replace(pLine, '//.*$', '');
end;

/// <summary>Declaring units of a name, in scan order (the runner's $decl[$k]).</summary>
function UnitsOf(pDecl: TDictionary<string, TArray<string>>; const pKey: string): TArray<string>;
begin
  if not pDecl.TryGetValue(pKey, Result) then
    Result:= nil;
end;

procedure TDLT4fs17V152DfmdupSingleDeclTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Decl: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-dfmdup');
  try
    var Src: string:= TDLPaths.Repo('src');
    var Files: TArray<string>:= TDirectory.GetFiles(Src, '*.pas', TSearchOption.soAllDirectories);
    for var F: string in Files do
      for var Line: string in TFile.ReadAllLines(F) do
      begin
        var M: TMatch:= TRegEx.Match(CodeOf(Line), '^\s*(TDfmNode|TDfmProp|TReemitDfmNode)\s*=\s*(class|record)\b', [roIgnoreCase]);
        if M.Success then
          Decl.AddOrSetValue(M.Groups[1].Value, UnitsOf(Decl, M.Groups[1].Value) + [ExtractFileName(F)]);
      end;
    var NodeUnits: TArray<string>:= UnitsOf(Decl, 'TDfmNode');
    FRec.Add(LabNode, Length(NodeUnits) = 1, 'found ' + Length(NodeUnits).ToString + ': ' + string.Join(', ', NodeUnits));

    var PropUnits: TArray<string>:= UnitsOf(Decl, 'TDfmProp');
    var InCommon: Integer:= 0;
    var Others: Integer:= 0;
    for var U: string in PropUnits do
    begin
      if SameText(U, CommonPas) then
        Inc(InCommon);
      if (not SameText(U, CommonPas)) and (not SameText(U, RepoCopyPas)) then
        Inc(Others);
    end;
    FRec.Add(LabProp, (InCommon = 1) and (Others = 0), 'found: ' + string.Join(', ', PropUnits));

    var ReemitUnits: TArray<string>:= UnitsOf(Decl, 'TReemitDfmNode');
    FRec.Add(LabReemit, (Length(ReemitUnits) = 1) and SameText(ReemitUnits[0], ReemitPas), 'found ' + Length(ReemitUnits).ToString);

    var Clash: TArray<string>:= nil;
    for var F: string in Files do
    begin
      var Sb: TStringBuilder:= TStringBuilder.Create;
      try
        var First: Boolean:= True;
        for var Line: string in TFile.ReadAllLines(F) do
        begin
          if not First then
            Sb.Append(#10);
          First:= False;
          Sb.Append(CodeOf(Line));
        end;
        var Txt: string:= Sb.ToString;
        if TRegEx.IsMatch(Txt, '\bTDfmNode\b', [roIgnoreCase]) and TRegEx.IsMatch(Txt, 'DRagLint\.Convert\.DfmReemit\b', [roIgnoreCase])
          and (not SameText(ExtractFileName(F), ReemitPas)) and (not TRegEx.IsMatch(Txt, 'DRagLint\.V151\.Dfm\.Common', [roIgnoreCase])) then
          Clash:= Clash + [ExtractFileName(F)];
      finally
        Sb.Free;
      end;
    end;
    FRec.Add(LabClash, Length(Clash) = 0, 'offenders: ' + string.Join(', ', Clash));

    // optional index cross-check: a scratch DB of the three declaring units
    var Idx: string:= Fx.P('units');
    TDirectory.CreateDirectory(Idx);
    for var Name: string in [CommonPas, ReemitPas, RepoCopyPas] do
      for var P: string in TDirectory.GetFiles(Src, Name, TSearchOption.soAllDirectories) do
        TFile.Copy(P, TPath.Combine(Idx, Name), True);
    var Db: string:= Fx.P('dfmdup.sqlite');
    TT3.Go(Fx, ['index', Idx, '--db', Db]);
    var Hits: Integer:= 0;
    for var L: string in TT3.Go(Fx, ['query', '--name', 'TDfmNode', '--exact', '--db', Db]).StdOut.Replace(#13#10, #10).Split([#10]) do
      if L.ToLower.Contains('tdfmnode') then
        Inc(Hits);
    FRec.Add(LabIndex, Hits = 1, 'got ' + Hits.ToString);
  finally
    Fx.Free;
    Decl.Free;
  end;
end;

procedure TDLT4fs17V152DfmdupSingleDeclTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V152DfmdupSingleDeclTest.T1S17DfmdupCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17DfmdupCheck', [LabNode, LabProp, LabReemit, LabClash, LabIndex]);
  TDUnitX.RegisterTestFixture(TDLT4fs17V152DfmdupSingleDeclTest);

end.
