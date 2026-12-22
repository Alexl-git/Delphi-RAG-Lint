unit DLT.T220psf22f.RefTypeHelpers;

/// <summary>Twin of run_ref_type_helpers.ps1: the two exports of DRagLint.Lint.RefTypeRules that other rules build on -- TypeDescendsFrom (H4) and StaticTypeLeafOfExpr (O1): dotted and call expressions answer their type, a member read off a call result is typed, a bare local at its use site is typed, the reader inside `with` answers only on proof, and a DB without ref_types answers '-' for every leaf while descent answers as before.</summary>
/// <remarks>Indexes uRhTypes.pas with the engine, builds RefTypeHelpersHarness.dpr with dcc64 under the t4e compiler gate (the runner read the same -U / -NS from drag-lint.dproj), runs the harness on the DB and on a copy with no ref_types (the runner did not drop the table: it indexed once, copied, and passed the `notable` flag; so does the twin). One test per Check of the runner (same ids). Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ref_type_helpers.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fRefTypeHelpersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RefTypeHelpersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

type
  /// <summary>One "the ON harness output holds this line" check of the runner.</summary>
  TOnCheck = record
    Id: string;
    Line: string;
  end;

function OnCheck(const pId, pLine: string): TOnCheck;
begin
  Result.Id:= pId;
  Result.Line:= pLine;
end;

function OnChecks: TArray<TOnCheck>;
begin
  Result:= [
    OnCheck('dotted: H.FLeaf is TRhLeaf', 'LEAF|H.FLeaf|TRhLeaf'),
    OnCheck('call: H.Make(1) is TRhMid', 'LEAF|H.Make(1)|TRhMid'),
    OnCheck('chain call: H.Names().Make(2) is TRhMid', 'LEAF|H.Names().Make(2)|TRhMid'),
    OnCheck('control: Zip.Zap has no type', 'LEAF|Zip.Zap|-'),
    OnCheck('call-rooted: H.Names().FLeaf is TRhLeaf', 'LEAF|H.Names().FLeaf|TRhLeaf'),
    OnCheck('call-rooted: RhFree().FLeaf (no args)', 'LEAF|RhFree().FLeaf|TRhLeaf'),
    OnCheck('call-rooted: RhFree2(1, 2).FLeaf (two args)', 'LEAF|RhFree2(1, 2).FLeaf|TRhLeaf'),
    OnCheck('call-rooted: a dotted hop after the calls', 'LEAF|H.Pick(1, 2).Names().Sub.FLeaf|TRhOther'),
    OnCheck('call-rooted: bare call on the implicit Self', 'LEAF|W23(Names().FLeaf)>Names().FLeaf|TRhLeaf'),
    OnCheck('control: H.Names().NoSuch has no type', 'LEAF|H.Names().NoSuch|-'),
    OnCheck('control: Zip.Make().Zap has no type', 'LEAF|Zip.Make().Zap|-'),
    OnCheck('hard-cast shape: RhOne(1).FLeaf still typed', 'LEAF|RhOne(1).FLeaf|TRhLeaf'),
    OnCheck('bare local: Q at RhUse(Q) is TRhLeaf', 'LEAF|RhUse(Q)>Q|TRhLeaf'),
    OnCheck('control: Q at its declaration has no type', 'LEAF|Q|-'),
    OnCheck('with: a subject member wins the local', 'LEAF|W01(Q)>Q|TRhOther'),
    OnCheck('with: complete subject without it, the local', 'LEAF|W02(Q)>Q|TRhLeaf'),
    OnCheck('with: bare member of the subject', 'LEAF|W05(FLeaf)>FLeaf|TRhOther'),
    OnCheck('with: chain on a proved local', 'LEAF|W07(H.FLeaf)>H.FLeaf|TRhLeaf'),
    OnCheck('with: a call on the subject', 'LEAF|W10(Names())>Names()|TRhOther'),
    OnCheck('with: Self is never a with member', 'LEAF|W13(Self.FLeaf)>Self.FLeaf|TRhLeaf'),
    OnCheck('with: T(x) that is a subject method, not a cast', 'LEAF|W20(TRhMid(1))>TRhMid(1)|TRhOther'),
    OnCheck('with: a call head on a complete subject, then a field', 'LEAF|W17(Names().FLeaf)>Names().FLeaf|TRhLeaf'),
    OnCheck('with: unknown for W03(Q)>Q', 'LEAF|W03(Q)>Q|-'),
    OnCheck('with: unknown for W04(Q)>Q', 'LEAF|W04(Q)>Q|-'),
    OnCheck('with: unknown for W06(H.FLeaf)>H.FLeaf', 'LEAF|W06(H.FLeaf)>H.FLeaf|-'),
    OnCheck('with: unknown for W08(TRhLeaf(Q))>TRhLeaf(Q)', 'LEAF|W08(TRhLeaf(Q))>TRhLeaf(Q)|-'),
    OnCheck('with: unknown for W09(Q as TRhLeaf)>Q as TRhLeaf', 'LEAF|W09(Q as TRhLeaf)>Q as TRhLeaf|-'),
    OnCheck('with: unknown for W11(TRhHolder(Q).FLeaf)>TRhHolder(Q).FLeaf', 'LEAF|W11(TRhHolder(Q).FLeaf)>TRhHolder(Q).FLeaf|-'),
    OnCheck('with: unknown for W12(RhFree().FLeaf)>RhFree().FLeaf', 'LEAF|W12(RhFree().FLeaf)>RhFree().FLeaf|-'),
    OnCheck('with: unknown for W14(TRhLeaf.Create)>TRhLeaf.Create', 'LEAF|W14(TRhLeaf.Create)>TRhLeaf.Create|-'),
    OnCheck('with: unknown for W15(RhFree())>RhFree()', 'LEAF|W15(RhFree())>RhFree()|-'),
    OnCheck('with: unknown for W18(TRhLeaf(Q))>TRhLeaf(Q)', 'LEAF|W18(TRhLeaf(Q))>TRhLeaf(Q)|-'),
    OnCheck('with: unknown for TRhHolder(Q)', 'LEAF|TRhHolder(Q)|-'),
    OnCheck('control: after the with Q is the local', 'LEAF|W99(Q)>Q|TRhLeaf'),
    OnCheck('control: a with first subject is not in its scope', 'LEAF|H.Sub|TRhShadow'),
    OnCheck('control: a with first subject cast answers', 'LEAF|TRhShadow(Q)|TRhShadow'),
    OnCheck('descent: TRhLeaf from TRhBase is yes', 'DESC|TRhLeaf|TRhBase|yes'),
    OnCheck('descent: case-insensitive', 'DESC|trhleaf|TRHMID|yes'),
    OnCheck('descent: a type descends from itself', 'DESC|TRhLeaf|TRhLeaf|yes'),
    OnCheck('control: unrelated ancestor is no', 'DESC|TRhLeaf|TRhOther|no'),
    OnCheck('control: TRhOther from TRhBase is no', 'DESC|TRhOther|TRhBase|no'),
    OnCheck('unfollowable: named ancestor is yes', 'DESC|TRhLibKid|TRhNowhere|yes'),
    OnCheck('unfollowable: other ancestor is unknown, never no', 'DESC|TRhLibKid|TRhBase|unknown'),
    OnCheck('control: unknown type is unknown', 'DESC|TNoSuchType|TRhBase|unknown')];
end;

const
  ID_NO_TABLE_LEAF = 'no table: every LEAF is -';
  ID_NODE = 'every expression reached a node';
  ID_NO_DOUBLE = 'no double row: G5 shape has ONE member-access';
  ID_G6 = 'G6: H.Names().FLeaf has ONE member-access';
  ID_G6W = 'G6: the write form binds the field too';
  ID_NO_TABLE_DESC = 'no table: descent answers as with the table';
  ID_BUILD = 'the harness compiles (dcc64)';

function CheckIds: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var C: TOnCheck in OnChecks do
    Result:= Result + [C.Id];
  Result:= Result + [ID_NO_TABLE_LEAF, ID_NODE, ID_NO_DOUBLE, ID_G6, ID_G6W, ID_NO_TABLE_DESC];
end;

function LinesWith(const pLines: TArray<string>; const pPrefix: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if L.StartsWith(pPrefix) then
      Result:= Result + [L];
end;

function CountRefs(pFx: TC4Fx; const pDb, pWhere: string): Integer;
begin
  Result:= -1;
  var Text: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--query', 'SELECT COUNT(*) FROM refs WHERE ' + pWhere, '--json']).StdOut;  // dl:ok sql-injection-concat@6ff8 -- test helper: pWhere is a literal passed by the calling test, run against a fixture DB
  var M: TMatch:= TRegEx.Match(Text, '"rows"\s*:\s*\[\s*\[\s*(\d+)');
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value);
end;

function LineOfText(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pText) then
      Exit(I + 1);
end;

procedure TDLT220psf22fRefTypeHelpersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22frth');
  try
    var Folder: string:= TDLPaths.Repo('tests\lint-project\ref-type-helpers');
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(TPath.Combine(Folder, 'uRhTypes.pas'), Fx.P('src\uRhTypes.pas'), True);
    var Db: string:= Fx.P('rth.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    TFile.Copy(Db, Db + '.notable', True);

    var Build: string:= Fx.P('build');
    TDirectory.CreateDirectory(Build);
    var Dpr: string:= TFile.ReadAllText(TPath.Combine(Folder, 'RefTypeHelpersHarness.dpr'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Build, 'RefTypeHelpersHarness.dpr'), Dpr.Replace('''..\..\..\src\', '''' + TDLPaths.Repo('src') + '\'), TEncoding.ASCII);
    var B: TDLProcResult:= TT4eDcc.Dcc64(Build, 'RefTypeHelpersHarness.dpr', TT4e6.CliDccArgs);
    var Built: Boolean:= B.StdOut.Contains('BUILD_EXITCODE=0');
    FRec.Add(ID_BUILD, Built, TrimRight(Copy(B.StdOut, 1, 400)));  // dl:ok large-magic-number@59be -- test code: size/timeout literal used once in this check, a named constant adds nothing

    var On: TArray<string>:= nil;
    var Off: TArray<string>:= nil;
    if Built then
    begin
      TT4e6.CopyTreeSitterDlls(TPath.Combine(Build, 'bin'));
      var H: string:= TPath.Combine(Build, 'bin\RefTypeHelpersHarness.exe');
      On:= TT4e6.Lines(TDLProcess.Run(H, [Db], Build, 120000).Both);  // dl:ok large-magic-number@c7a9 -- test code: size/timeout literal used once in this check, a named constant adds nothing
      Off:= TT4e6.Lines(TDLProcess.Run(H, [Db + '.notable', 'notable'], Build, 120000).Both);  // dl:ok large-magic-number@d095 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    end;
    var OnText: string:= string.Join(#10, On);

    for var C: TOnCheck in OnChecks do
    begin
      var Hit: Boolean:= False;
      for var L: string in On do
        if L.TrimRight = C.Line then
          Hit:= True;
      FRec.Add(C.Id, Hit, 'missing line: ' + C.Line);
    end;

    var OffLeaf: TArray<string>:= LinesWith(Off, 'LEAF|');
    var OnLeaf: TArray<string>:= LinesWith(On, 'LEAF|');
    var AllDash: Boolean:= True;
    for var L: string in OffLeaf do
      if not L.TrimRight.EndsWith('|-') then
        AllDash:= False;
    FRec.Add(ID_NO_TABLE_LEAF, (Length(OffLeaf) = Length(OnLeaf)) and (Length(OffLeaf) > 4) and AllDash);
    FRec.Add(ID_NODE, not OnText.Contains('|?node'), 'a ?node line is present');

    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('src\uRhTypes.pas'));
    var L1: Integer:= LineOfText(Src, 'M:= RhOne(1).FLeaf;');
    var L2: Integer:= LineOfText(Src, 'M:= H.Names().FLeaf;');
    var L3: Integer:= LineOfText(Src, 'H.Names().FLeaf:= nil;');
    FRec.Add(ID_NO_DOUBLE, CountRefs(Fx, Db, 'start_line = ' + IntToStr(L1) + ' AND name_text = ''FLeaf'' AND kind = ''member-access''') = 1);
    FRec.Add(ID_G6, CountRefs(Fx, Db, 'start_line = ' + IntToStr(L2) + ' AND name_text = ''FLeaf'' AND kind = ''member-access'' AND receiver_text = ''H.Names()''') = 1);
    FRec.Add(ID_G6W, CountRefs(Fx, Db, 'start_line = ' + IntToStr(L3) + ' AND name_text = ''FLeaf'' AND kind = ''member-access'' AND symbol_id IS NOT NULL') = 1);

    var OnDesc: TArray<string>:= LinesWith(On, 'DESC|');
    var OffDesc: TArray<string>:= LinesWith(Off, 'DESC|');
    for var I: Integer:= 0 to High(OnDesc) do
      OnDesc[I]:= OnDesc[I].TrimRight;
    for var I: Integer:= 0 to High(OffDesc) do
      OffDesc[I]:= OffDesc[I].TrimRight;
    FRec.Add(ID_NO_TABLE_DESC, string.Join(',', OffDesc) = string.Join(',', OnDesc), 'on=' + string.Join(',', OnDesc) + ' off=' + string.Join(',', OffDesc));
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fRefTypeHelpersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fRefTypeHelpersTest.T1RefTypeHelpersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RefTypeHelpersCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psf22fRefTypeHelpersTest);

end.
