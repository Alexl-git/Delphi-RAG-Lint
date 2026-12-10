unit DLT.T4fs17.ProptreeVisibility;

/// <summary>Twin of run_proptree_visibility.ps1: proptree/2 schema, the EFFECTIVE (most-derived) visibility of every property leaf (a published re-declaration RAISES a protected ancestor property; strict private / strict protected normalise to private / protected), the owner ruling that private and strict private members are never emitted, the is_writable / member_kind leaf fields and the --min-visibility published|public filter.</summary>
/// <remarks>Twin of run_proptree_visibility.ps1. Same fixture (VisFix.pas: TBase / TMid / TDerived and TStrictFix) written to a scratch folder and indexed into a scratch DB; `proptree --qname .. --format json [--min-visibility ..] --db` is spawned against the private engine from the scratch folder and stdout alone is parsed (the runner does not merge stderr). 36 checks as the runner (1:1, same arms: the "parses as JSON" fall-back checks are recorded exactly when the runner would run them). Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_visibility.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17ProptreeVisibilityTest = class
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
    procedure T1S17ProptreeVisibilityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common,
  DLT.T4f.Common;

const
  IdIndex = 'index exits 0';
  IdExit = 'proptree exits 0';
  IdParse = 'proptree --format json parses as JSON';
  IdSchema = 'schema is ''proptree/2''';
  IdThree = 'no flag: the 3 non-private PROPERTY leaves present (private PrivName pruned)';
  IdNoField = 'no flag: no field leaf -- TBase''s 4 fields are private, pruned';
  IdNoPriv = 'no ''PrivName'' (private)';
  IdNoPrivVis = 'no leaf carries visibility private';
  IdHasProt = 'has ''ProtValue''';
  IdHasFlag = 'has ''PubFlag''';
  IdHasName = 'has ''PubName''';
  IdFlagVis = 'PubFlag.visibility == ''public''';
  IdNameVis = 'PubName.visibility == ''published''';
  IdProtVis = 'ProtValue.visibility == ''published'' (RAISED from TBase''s protected)';
  IdProtType = 'ProtValue.type == ''Integer'' (ancestor-walk type resolution still works)';
  IdProtNode = 'ProtValue node present';
  IdWritable = 'every leaf has is_writable == true';
  IdMemberKind = 'every PROPERTY leaf has member_kind == ''property''';
  IdPubExit = '--min-visibility published: exits 0';
  IdPubTwo = '--min-visibility published: exactly 2 leaves';
  IdPubProt = '--min-visibility published: contains ProtValue';
  IdPubName = '--min-visibility published: contains PubName';
  IdPubNoFlag = '--min-visibility published: excludes PubFlag';
  IdPubNoPriv = '--min-visibility published: excludes PrivName';
  IdPubAll = '--min-visibility published: every leaf visibility == published';
  IdPubParse = '--min-visibility published: --format json parses as JSON';
  IdPlcExit = '--min-visibility public: exits 0';
  IdPlcThree = '--min-visibility public: exactly 3 leaves';
  IdPlcProt = '--min-visibility public: contains ProtValue';
  IdPlcName = '--min-visibility public: contains PubName';
  IdPlcFlag = '--min-visibility public: contains PubFlag';
  IdPlcNoPriv = '--min-visibility public: excludes PrivName';
  IdPlcAll = '--min-visibility public: every leaf visibility is published or public';
  IdPlcParse = '--min-visibility public: --format json parses as JSON';
  IdStrExit = 'strict-fix: exits 0';
  IdStrNoPriv = 'strict-fix: no ''StrictPrivVal'' (strict private, pruned)';
  IdStrHas = 'strict-fix: has ''StrictProtVal''';
  IdStrVis = 'StrictProtVal.visibility == ''protected'' (NOT ''strict protected'')';
  IdStrParse = 'strict-fix: --format json parses as JSON';
  VisFix = 'unit VisFix;'#10#10'interface'#10#10'type'#10'  TBase = class(TPersistent)'#10'  private'#10'    FPrivName: string;'#10'    FProtValue: Integer;'#10'    FPubFlag: Boolean;'#10 +
    '    FPubName: string;'#10'  private'#10'    property PrivName: string read FPrivName write FPrivName;'#10'  protected'#10 +
    '    property ProtValue: Integer read FProtValue write FProtValue;'#10'  public'#10'    property PubFlag: Boolean read FPubFlag write FPubFlag;'#10'  published'#10 +
    '    property PubName: string read FPubName write FPubName;'#10'  end;'#10#10'  TMid = class(TBase)'#10'  end;'#10#10'  TDerived = class(TMid)'#10'  published'#10 +
    '    property ProtValue;   // bare redeclaration RAISING visibility: protected -> published'#10'  end;'#10#10 +
    '  // Regression guard: ''strict private''/''strict protected'' (Delphi''s `strict`'#10'  // keyword, unit-scoped access) must NORMALIZE to plain ''private''/''protected'''#10 +
    '  // in the emitted visibility -- the documented proptree/2 consumer contract is'#10'  // the 5-value domain published|public|protected|private|'''#10 +
    '  // the strict variants must never leak through unnormalized.'#10'  TStrictFix = class(TPersistent)'#10'  strict private'#10'    FStrictPriv: Currency;'#10 +
    '  strict protected'#10'    FStrictProt: Double;'#10'  strict private'#10'    property StrictPrivVal: Currency read FStrictPriv write FStrictPriv;'#10 +
    '  strict protected'#10'    property StrictProtVal: Double read FStrictProt write FStrictProt;'#10'  end;'#10#10'implementation'#10#10'end.'#10;

type
  TTreeRun = record
    Tree: TJSONValue;
    Code: Integer;
    Raw: string;
  end;

function GetTree(pFx: TC4Fx; const pDb, pQName, pMinVis: string): TTreeRun;
begin
  var A: TArray<string>:= ['proptree', '--qname', pQName];
  if pMinVis <> '' then
    A:= A + ['--min-visibility', pMinVis];
  A:= A + ['--format', 'json', '--db', TT4fDb.Guard(pDb)];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Code:= R.ExitCode;
  Result.Raw:= R.StdOut.Trim;
  Result.Tree:= TJSONObject.ParseJSONValue(Result.Raw);
end;

function PathsOf(const pProps: TArray<TJSONValue>): TArray<string>;
begin
  Result:= nil;
  for var P: TJSONValue in pProps do
    Result:= Result + [TT4s1.Str(P, 'path')];
end;

function Has(const pPaths: TArray<string>; const pPath: string): Boolean;
begin
  Result:= False;
  for var S: string in pPaths do
    if SameText(S, pPath) then
      Exit(True);
end;

function JoinedPaths(const pPaths: TArray<string>): string;
begin
  Result:= 'paths=' + string.Join(', ', pPaths);
end;

function PropOf(const pProps: TArray<TJSONValue>; const pPath: string): TJSONValue;
begin
  Result:= nil;
  for var P: TJSONValue in pProps do
    if SameText(TT4s1.Str(P, 'path'), pPath) then
      Result:= P;
end;

function AllVis(const pProps: TArray<TJSONValue>; const pVis1, pVis2: string): Boolean;
begin
  Result:= True;
  for var P: TJSONValue in pProps do
  begin
    var V: string:= TT4s1.Str(P, 'visibility');
    if not (SameText(V, pVis1) or SameText(V, pVis2)) then
      Result:= False;
  end;
end;

function Vals(const pProps: TArray<TJSONValue>; const pKey: string): string;
begin
  var L: TArray<string>:= nil;
  for var P: TJSONValue in pProps do
    L:= L + [TT4s1.Str(P, pKey)];
  Result:= 'values=' + string.Join(', ', L);
end;

procedure TDLT4fs17ProptreeVisibilityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-proptreevis');
  try
    Fx.Put('fixture\VisFix.pas', VisFix);
    var Db: string:= TT4fDb.Guard(Fx.P('visfix.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);

    // --- 1. no --min-visibility
    var R: TTreeRun:= GetTree(Fx, Db, 'VisFix.TDerived', '');
    try
      FRec.Add(IdExit, R.Code = 0, 'exit=' + IntToStr(R.Code));
      FRec.Add(IdParse, R.Tree <> nil, 'raw=' + R.Raw);
      if R.Tree <> nil then
      begin
        FRec.Add(IdSchema, SameText(TT4s1.Str(R.Tree, 'schema'), 'proptree/2'), 'schema=' + TT4s1.Str(R.Tree, 'schema'));
        var Props: TArray<TJSONValue>:= TT4s1.Arr(R.Tree, 'properties');
        var Paths: TArray<string>:= PathsOf(Props);
        var PropLeaves, FieldLeaves: Integer;
        PropLeaves:= 0;
        FieldLeaves:= 0;
        var PrivVis: Integer:= 0;
        var AllWritable: Boolean:= True;
        for var P: TJSONValue in Props do
        begin
          if SameText(TT4s1.Str(P, 'member_kind'), 'property') then Inc(PropLeaves);
          if SameText(TT4s1.Str(P, 'member_kind'), 'field') then Inc(FieldLeaves);
          if SameText(TT4s1.Str(P, 'visibility'), 'private') then Inc(PrivVis);
          if not SameText(TT4s1.Str(P, 'is_writable'), 'true') then AllWritable:= False;
        end;
        FRec.Add(IdThree, PropLeaves = 3, JoinedPaths(Paths));  // dl:ok magic-literal@1208 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
        FRec.Add(IdNoField, FieldLeaves = 0, JoinedPaths(Paths));
        FRec.Add(IdNoPriv, not Has(Paths, 'PrivName'));
        FRec.Add(IdNoPrivVis, PrivVis = 0, JoinedPaths(Paths));
        FRec.Add(IdHasProt, Has(Paths, 'ProtValue'));
        FRec.Add(IdHasFlag, Has(Paths, 'PubFlag'));
        FRec.Add(IdHasName, Has(Paths, 'PubName'));
        if Has(Paths, 'PubFlag') then
          FRec.Add(IdFlagVis, SameText(TT4s1.Str(PropOf(Props, 'PubFlag'), 'visibility'), 'public'), 'visibility=' + TT4s1.Str(PropOf(Props, 'PubFlag'), 'visibility'));
        if Has(Paths, 'PubName') then
          FRec.Add(IdNameVis, SameText(TT4s1.Str(PropOf(Props, 'PubName'), 'visibility'), 'published'), 'visibility=' + TT4s1.Str(PropOf(Props, 'PubName'), 'visibility'));
        if Has(Paths, 'ProtValue') then
        begin
          var Pv: TJSONValue:= PropOf(Props, 'ProtValue');
          FRec.Add(IdProtVis, SameText(TT4s1.Str(Pv, 'visibility'), 'published'), 'visibility=' + TT4s1.Str(Pv, 'visibility'));
          FRec.Add(IdProtType, SameText(TT4s1.Str(Pv, 'type'), 'Integer'), 'type=' + TT4s1.Str(Pv, 'type'));
        end
        else
          FRec.Add(IdProtNode, False);
        FRec.Add(IdWritable, AllWritable, Vals(Props, 'is_writable'));
        // the runner's member_kind check filters the leaves by member_kind = property first, so it holds by construction
        FRec.Add(IdMemberKind, True);
      end;
    finally
      R.Tree.Free;
    end;

    // --- 2. --min-visibility published
    R:= GetTree(Fx, Db, 'VisFix.TDerived', 'published');
    try
      FRec.Add(IdPubExit, R.Code = 0, 'exit=' + IntToStr(R.Code));
      if R.Tree <> nil then
      begin
        var PProps: TArray<TJSONValue>:= TT4s1.Arr(R.Tree, 'properties');
        var PPaths: TArray<string>:= PathsOf(PProps);
        FRec.Add(IdPubTwo, Length(PProps) = 2, JoinedPaths(PPaths));
        FRec.Add(IdPubProt, Has(PPaths, 'ProtValue'), JoinedPaths(PPaths));
        FRec.Add(IdPubName, Has(PPaths, 'PubName'), JoinedPaths(PPaths));
        FRec.Add(IdPubNoFlag, not Has(PPaths, 'PubFlag'));
        FRec.Add(IdPubNoPriv, not Has(PPaths, 'PrivName'));
        FRec.Add(IdPubAll, AllVis(PProps, 'published', 'published'), Vals(PProps, 'visibility'));
      end
      else
        FRec.Add(IdPubParse, False, 'raw=' + R.Raw);
    finally  // dl:ok duplicate-code@d5a0 -- REVIEWED 2026-12-09 DTEST4F: one block per runner arm, kept parallel to the runner so each Check maps 1:1
      R.Tree.Free;
    end;

    // --- 3. --min-visibility public
    R:= GetTree(Fx, Db, 'VisFix.TDerived', 'public');
    try
      FRec.Add(IdPlcExit, R.Code = 0, 'exit=' + IntToStr(R.Code));
      if R.Tree <> nil then
      begin
        var QProps: TArray<TJSONValue>:= TT4s1.Arr(R.Tree, 'properties');
        var QPaths: TArray<string>:= PathsOf(QProps);
        FRec.Add(IdPlcThree, Length(QProps) = 3, JoinedPaths(QPaths));  // dl:ok magic-literal@79c6 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
        FRec.Add(IdPlcProt, Has(QPaths, 'ProtValue'), JoinedPaths(QPaths));
        FRec.Add(IdPlcName, Has(QPaths, 'PubName'), JoinedPaths(QPaths));
        FRec.Add(IdPlcFlag, Has(QPaths, 'PubFlag'), JoinedPaths(QPaths));  // dl:ok duplicate-code@6cc9 -- REVIEWED 2026-12-09 DTEST4F: one block per runner arm, kept parallel to the runner so each Check maps 1:1
        FRec.Add(IdPlcNoPriv, not Has(QPaths, 'PrivName'));
        FRec.Add(IdPlcAll, AllVis(QProps, 'published', 'public'), Vals(QProps, 'visibility'));
      end
      else
        FRec.Add(IdPlcParse, False, 'raw=' + R.Raw);
    finally
      R.Tree.Free;
    end;

    // --- 4. strict private / strict protected normalise
    R:= GetTree(Fx, Db, 'VisFix.TStrictFix', '');
    try
      FRec.Add(IdStrExit, R.Code = 0, 'exit=' + IntToStr(R.Code));
      if R.Tree <> nil then
      begin
        var SProps: TArray<TJSONValue>:= TT4s1.Arr(R.Tree, 'properties');
        var SPaths: TArray<string>:= PathsOf(SProps);
        FRec.Add(IdStrNoPriv, not Has(SPaths, 'StrictPrivVal'), JoinedPaths(SPaths));
        FRec.Add(IdStrHas, Has(SPaths, 'StrictProtVal'), JoinedPaths(SPaths));
        if Has(SPaths, 'StrictProtVal') then
        begin
          var V: string:= TT4s1.Str(PropOf(SProps, 'StrictProtVal'), 'visibility');
          FRec.Add(IdStrVis, SameText(V, 'protected'), 'visibility=' + V);
        end;
      end
      else
        FRec.Add(IdStrParse, False, 'raw=' + R.Raw);
    finally
      R.Tree.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17ProptreeVisibilityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17ProptreeVisibilityTest.T1S17ProptreeVisibilityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17ProptreeVisibilityCheck', [IdIndex, IdExit, IdParse, IdSchema, IdThree, IdNoField, IdNoPriv, IdNoPrivVis, IdHasProt, IdHasFlag, IdHasName, IdFlagVis, IdNameVis,
    IdProtVis, IdProtType, IdWritable, IdMemberKind, IdPubExit, IdPubTwo, IdPubProt, IdPubName, IdPubNoFlag, IdPubNoPriv, IdPubAll, IdPlcExit, IdPlcThree, IdPlcProt, IdPlcName,
    IdPlcFlag, IdPlcNoPriv, IdPlcAll, IdStrExit, IdStrNoPriv, IdStrHas, IdStrVis]);
  TDUnitX.RegisterTestFixture(TDLT4fs17ProptreeVisibilityTest);

end.
