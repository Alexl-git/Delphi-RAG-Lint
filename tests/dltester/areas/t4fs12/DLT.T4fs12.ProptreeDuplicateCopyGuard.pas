unit DLT.T4fs12.ProptreeDuplicateCopyGuard;

/// <summary>Twin of run_proptree_duplicate_copy_guard.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): when a candidate set reaching the ancestor scope rule holds several CONTENT-IDENTICAL copies of one declaration they are collapsed to one candidate, but copies that genuinely differ still decline. CASE A two byte-identical copies of MidKit (the defect; the precondition rows are asserted, not assumed), CASE P the positive control (a single copy), CASE N the negative control (the second copy differs: Marker still declines and is never the decoy type).</summary>
/// <remarks>Twin of run_proptree_duplicate_copy_guard.ps1, check for check (17 labels, loop-free; the runner's "$Name: index exits 0" is the three ids A / P / N). Each case is indexed with `index &lt;dir&gt; --db &lt;case&gt;.sqlite` and read with `query --qname ... --json` and `proptree --qname ... --format json --no-write-back`, stdout only. Spawns the private engine on scratch DBs; no real DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_duplicate_copy_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ProptreeDuplicateCopyGuardTest = class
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
    procedure T1DuplicateCopyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs12.ProptreeCommon;

const
  IdIdxA = 'A: index exits 0';
  IdIdxP = 'P: index exits 0';
  IdIdxN = 'N: index exits 0';
  IdPre1 = 'precondition: MidKit.TMidKit has exactly 2 class rows';
  IdPre2 = 'precondition: the 2 rows have identical heritage';
  IdPre3 = 'precondition: the 2 rows have identical span';
  IdPre4 = 'precondition: the 2 rows are in DIFFERENT files';
  IdA1 = 'CASE A: ''Name'' is a top-level leaf of RootKit.TRootKit';
  IdA2 = 'CASE A: ''Name'' is declared in BaseKit.TBaseKit';
  IdA3 = 'CASE A: ''Tag'' is a top-level leaf of RootKit.TRootKit';
  IdA4 = 'CASE A: Marker resolves to ''TMarkA''';
  IdP1 = 'CASE P: single copy -- ''Name'' is present';
  IdP2 = 'CASE P: single copy -- Marker resolves to ''TMarkA''';
  IdN1 = 'CASE N: differing copies -- Marker still declines';
  IdN2 = 'CASE N: differing copies -- ''Name'' still absent';
  IdN3 = 'CASE N: differing copies -- Marker is NOT the decoy type';
  IdN4 = 'CASE N: differing copies -- Marker is NOT ''TMarkA'' either';

  BaseKit = '''
    unit BaseKit;

    interface

    type
      TBaseKit = class(TObject)
      private
        FName: string;
        FTag : Integer;
      published
        property Name: string read FName write FName;
        property Tag : Integer read FTag write FTag;
      end;

    implementation

    end.
    ''';

  MidKit = '''
    unit MidKit;

    interface

    uses
      BaseKit;

    type
      TMarkA = (mkA1, mkA2);

      TMidKit = class(TBaseKit)
      private
        FMarker: TMarkA;
      published
        property Marker: TMarkA read FMarker write FMarker;
      end;

    implementation

    end.
    ''';

  // CASE N's second copy: same unit name and class name, DIFFERENT content -- a different ancestor and Marker type.
  MidKitDecoy = '''
    unit MidKit;

    interface

    type
      TMarkDecoy = (mkD1, mkD2);

      TDecoyKit = class(TObject)
      end;

      TMidKit = class(TDecoyKit)
      private
        FMarker: TMarkDecoy;
      published
        property Marker: TMarkDecoy read FMarker write FMarker;
      end;

    implementation

    end.
    ''';

  RootKit = '''
    unit RootKit;

    interface

    uses
      MidKit;

    type
      TRootKit = class(TMidKit)
      published
        property Marker;
      end;

    implementation

    end.
    ''';

/// <summary>The runners' Describe: 'ABSENT' for no node, else the node's field as a string.</summary>
function Describe(pProp: TJSONObject; const pField: string): string;
begin
  Result:= (if pProp = nil then 'ABSENT' else PtVal(pProp, pField));
end;

/// <summary>The runners' Build-Db: writes the case files under the case folder, indexes the folder into the case DB and records the exit-0 check.</summary>
function BuildDb(pFx: TC4Fx; pRec: TC4Rec; const pName, pId: string; const pFiles: array of string): string;
begin
  var I: Integer:= 0;
  while I < Length(pFiles) do
  begin
    pFx.Put(pName + '\' + pFiles[I], pFiles[I + 1]);
    Inc(I, 2);
  end;
  Result:= TT4fDb.Guard(pFx.P(pName + '.sqlite'));
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pFx.P(pName), '--db', Result], '');
  pRec.Add(pId, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
end;

/// <summary>The runners' Get-Prop: the proptree node whose path is exactly pPath, or nil; pKeep collects the parsed tree so the caller frees it.</summary>
function GetProp(const pDb, pQName, pPath: string; var pKeep: TArray<TJSONValue>): TJSONObject;
var
  Code: Integer;
begin
  var Tree: TJSONValue:= PtParse(PtRun('', ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb, '--no-write-back'], Code));
  if Tree <> nil then
    pKeep:= pKeep + [Tree];
  Result:= PtNode(Tree, pPath);
end;

procedure TDLT4fs12ProptreeDuplicateCopyGuardTest.SetupFixture;
var
  Keep: TArray<TJSONValue>;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-dupcopy');
  try
    // CASE A: two byte-identical copies
    var DbA: string:= BuildDb(Fx, FRec, 'A', IdIdxA, ['lib\Base\BaseKit.pas', BaseKit, 'lib\Sources\MidKit.pas', MidKit,
      'lib\WinArm64EC\MidKit.pas', MidKit, 'app\RootKit.pas', RootKit]);
    var Code: Integer;
    var Rows: TJSONValue:= PtParse(PtRun('', ['query', '--qname', 'MidKit.TMidKit', '--json', '--db', DbA], Code));
    Keep:= Keep + [Rows];
    var Class2: TArray<TJSONObject>:= nil;
    if Rows is TJSONArray then
    begin
      for var V: TJSONValue in TJSONArray(Rows) do
        if (V is TJSONObject) and (PtVal(V, 'kind') = 'class') then
          Class2:= Class2 + [TJSONObject(V)];
    end
    else if (Rows is TJSONObject) and (PtVal(Rows, 'kind') = 'class') then
      Class2:= [TJSONObject(Rows)];
    FRec.Add(IdPre1, Length(Class2) = 2, 'count=' + IntToStr(Length(Class2)));
    if Length(Class2) = 2 then
    begin
      FRec.Add(IdPre2, SameText(PtVal(Class2[0], 'heritage').Trim, PtVal(Class2[1], 'heritage').Trim), PtVal(Class2[0], 'heritage') + ' vs ' + PtVal(Class2[1], 'heritage'));
      FRec.Add(IdPre3, (PtVal(Class2[0], 'start_line') = PtVal(Class2[1], 'start_line')) and (PtVal(Class2[0], 'end_line') = PtVal(Class2[1], 'end_line')), 'span');
      FRec.Add(IdPre4, PtVal(Class2[0], 'file_id') <> PtVal(Class2[1], 'file_id'), 'file_id');
    end
    else
    begin
      FRec.Add(IdPre2, False, 'not evaluated: the precondition rows are not 2');
      FRec.Add(IdPre3, False, 'not evaluated: the precondition rows are not 2');
      FRec.Add(IdPre4, False, 'not evaluated: the precondition rows are not 2');
    end;
    var AName: TJSONObject:= GetProp(DbA, 'RootKit.TRootKit', 'Name', Keep);
    var ATag: TJSONObject:= GetProp(DbA, 'RootKit.TRootKit', 'Tag', Keep);
    var AMarker: TJSONObject:= GetProp(DbA, 'RootKit.TRootKit', 'Marker', Keep);
    FRec.Add(IdA1, AName <> nil, 'got: ' + Describe(AName, 'path'));
    FRec.Add(IdA2, Describe(AName, 'declared_in') = 'BaseKit.TBaseKit', 'got: ' + Describe(AName, 'declared_in'));
    FRec.Add(IdA3, ATag <> nil, 'got: ' + Describe(ATag, 'path'));
    FRec.Add(IdA4, Describe(AMarker, 'type') = 'TMarkA', 'got: ' + Describe(AMarker, 'type'));
    // CASE P: positive control, single copy
    var DbP: string:= BuildDb(Fx, FRec, 'P', IdIdxP, ['lib\Base\BaseKit.pas', BaseKit, 'lib\Sources\MidKit.pas', MidKit, 'app\RootKit.pas', RootKit]);
    var PName: TJSONObject:= GetProp(DbP, 'RootKit.TRootKit', 'Name', Keep);
    var PMarker: TJSONObject:= GetProp(DbP, 'RootKit.TRootKit', 'Marker', Keep);
    FRec.Add(IdP1, PName <> nil, 'got: ' + Describe(PName, 'path'));
    FRec.Add(IdP2, Describe(PMarker, 'type') = 'TMarkA', 'got: ' + Describe(PMarker, 'type'));
    // CASE N: negative control, copies that genuinely differ
    var DbN: string:= BuildDb(Fx, FRec, 'N', IdIdxN, ['lib\Base\BaseKit.pas', BaseKit, 'lib\Sources\MidKit.pas', MidKit,
      'lib\WinArm64EC\MidKit.pas', MidKitDecoy, 'app\RootKit.pas', RootKit]);
    var NName: TJSONObject:= GetProp(DbN, 'RootKit.TRootKit', 'Name', Keep);
    var NMarker: TJSONObject:= GetProp(DbN, 'RootKit.TRootKit', 'Marker', Keep);
    var NType: string:= Describe(NMarker, 'type');
    FRec.Add(IdN1, NType = 'unknown', 'got: ' + NType);
    FRec.Add(IdN2, NName = nil, 'got: ' + Describe(NName, 'declared_in'));
    FRec.Add(IdN3, NType <> 'TMarkDecoy', 'got: ' + NType);
    FRec.Add(IdN4, NType <> 'TMarkA', 'got: ' + NType);
  finally
    for var V: TJSONValue in Keep do
      V.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs12ProptreeDuplicateCopyGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ProptreeDuplicateCopyGuardTest.T1DuplicateCopyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DuplicateCopyCheck', [IdIdxA, IdPre1, IdPre2, IdPre3, IdPre4, IdA1, IdA2, IdA3, IdA4, IdIdxP, IdP1, IdP2, IdIdxN, IdN1, IdN2, IdN3, IdN4]);
  TDUnitX.RegisterTestFixture(TDLT4fs12ProptreeDuplicateCopyGuardTest);

end.
