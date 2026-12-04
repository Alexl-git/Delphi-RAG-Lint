unit DLT.T2c4.SemanticsControls;

/// <summary>`convert-apply` semantics controls: a converted ParamData LOADS into the REAL FireDAC classes (F4, with a positive
/// control), rule scope (F1: a #mapping applies in its block only, a file-scope #link applies everywhere and on .pas sites), a
/// published Left/Top follows the rules (F6), and the target's redeclared default wins over three units and a generic ancestor
/// (F2, G1).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_semantics_controls.ps1 (25 checks -> 25 tests, same expectations; the fixture
/// is written fresh into a scratch folder; the FireDacLoad and DfmLoadCheck checkers and the dcc64 compile are built through
/// TC4Fx). The runs happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_semantics_controls.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4SemanticsControlsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure SemanticsControlsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions;

const
  LIB_S = '''
    unit LibS;

    interface

    uses
      System.Classes;

    type
      TGenKind = (gkNone, gkAuto, gkMan);

      TSrcDb = class(TComponent)
      private
        FMode: TGenKind;
        FHint: string;
      published
        property Mode: TGenKind read FMode write FMode default gkNone;
        property Hint: string read FHint write FHint;
      end;

      TSrcTbl = class(TComponent)
      private
        FMode: TGenKind;
        FHint: string;
      published
        property Mode: TGenKind read FMode write FMode default gkNone;
        property Hint: string read FHint write FHint;
      end;

      TSrcLbl = class(TComponent)
      private
        FLeft   : Integer;
        FTop    : Integer;
        FCaption: string;
      published
        property Left: Integer read FLeft write FLeft;
        property Top: Integer read FTop write FTop;
        property Caption: string read FCaption write FCaption;
      end;

      TSrcLblN = class(TSrcLbl)
      end;

      TBaseFld = class(TComponent)
      private
        FGen: TGenKind;
      published
        property Gen: TGenKind read FGen write FGen default gkNone;
      end;

      TSrcAuto = class(TBaseFld)
      end;

      TGenBase<T> = class(TComponent)
      private
        FGen: TGenKind;
      published
        property Gen: TGenKind read FGen write FGen default gkNone;
      end;

      TSrcG = class(TGenBase<Integer>)
      end;

    implementation

    end.
    ''';
  LIB_M = '''
    unit LibM;

    interface

    uses
      System.Classes, LibS;

    type
      TMidFld = class(TBaseFld)
      end;

    implementation

    end.
    ''';
  LIB_T = '''
    unit LibT;

    interface

    uses
      System.Classes, LibS, LibM;

    type
      TDstConn = class(TComponent)
      private
        FKind  : TGenKind;
        FRemark: string;
      published
        property Kind: TGenKind read FKind write FKind default gkNone;
        property Remark: string read FRemark write FRemark;
      end;

      TDstTbl = class(TComponent)
      private
        FKind  : TGenKind;
        FRemark: string;
      published
        property Kind: TGenKind read FKind write FKind default gkNone;
        property Remark: string read FRemark write FRemark;
      end;

      TDstLbl = class(TComponent)
      private
        FLeft   : Integer;
        FTop    : Integer;
        FCaption: string;
      published
        property Left: Integer read FLeft write FLeft;
        property Top: Integer read FTop write FTop;
        property Caption: string read FCaption write FCaption;
      end;

      TDstAuto2 = class(TMidFld)
      published
        property Gen default gkAuto;
      end;

      TDstG = class(TGenBase<Integer>)
      published
        property Gen default gkAuto;
      end;

    implementation

    end.
    ''';
  SCOPE_PAS = '''
    unit ScopeDM;

    interface

    uses
      System.Classes, LibS;

    type
      TScopeDM = class(TDataModule)
        db: TSrcDb;
        tbl: TSrcTbl;
        lbl: TSrcLbl;
        lbn: TSrcLblN;
        fa: TSrcAuto;
        fg: TSrcG;
      public
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TScopeDM.Touch;
    begin
      db.Hint := 'x';
      tbl.Hint := 'y';
    end;

    end.
    ''';
  SCOPE_DFM = '''
    object ScopeDM: TScopeDM
      object db: TSrcDb
        Mode = gkAuto
        Hint = 'dh'
        Left = 10
        Top = 20
      end
      object tbl: TSrcTbl
        Mode = gkAuto
        Hint = 'th'
      end
      object lbl: TSrcLbl
        Left = 5
        Top = 6
        Caption = 'a'
      end
      object lbn: TSrcLblN
        Left = 7
        Top = 8
        Caption = 'b'
      end
      object fa: TSrcAuto
      end
      object fg: TSrcG
      end
    end
    ''';
  SCOPE_RULES = '''
    #link Remark <- Hint

    #convert LibS.TSrcDb -> LibT.TDstConn, LibT
    #mapping M from LibS.TGenKind to LibT.TDstConn
    #mapping M #when Mode = gkAuto -> Kind = gkMan
    #mapping M #else -> Kind = gkNone
    #apply M

    #convert LibS.TSrcTbl -> LibT.TDstTbl, LibT
    #ignore Mode

    #convert LibS.TSrcLbl -> LibT.TDstLbl, LibT
    #link Left <- Left
    #link Top <- Top
    #link Caption <- Caption

    #convert LibS.TSrcLblN -> LibT.TDstLbl, LibT
    #link Caption <- Caption

    #convert LibS.TSrcAuto -> LibT.TDstAuto2, LibT
    #link Gen <- Gen

    #convert LibS.TSrcG -> LibT.TDstG, LibT
    #link Gen <- Gen
    ''';
  BDE_STUB = '''
    unit BdeStub;

    interface

    uses
      System.Classes, Data.DB;

    type
      TQParam = class(TCollectionItem)
      private
        FName     : string;
        FDataType : TFieldType;
        FParamType: TParamType;
        FValue    : Variant;
      published
        property DataType: TFieldType read FDataType write FDataType default ftUnknown;
        property Name: string read FName write FName;
        property ParamType: TParamType read FParamType write FParamType default ptUnknown;
        property Value: Variant read FValue write FValue;
      end;

      TQParams = class(TCollection)
      private
        function GetItem(Index: Integer): TQParam;
      public
        property Items[Index: Integer]: TQParam read GetItem; default;
      end;

      TQuery = class(TComponent)
      private
        FParams: TQParams;
      published
        property Params: TQParams read FParams write FParams stored False;
      end;

    implementation

    function TQParams.GetItem(Index: Integer): TQParam;
    begin
      Result := TQParam(inherited GetItem(Index));
    end;

    end.
    ''';
  FD_STUB = '''
    unit FdStub;

    interface

    uses
      System.Classes, Data.DB;

    type
      TFDParam = class(TCollectionItem)
      private
        FName     : string;
        FDataType : TFieldType;
        FParamType: TParamType;
        FValue    : Variant;
        FSize     : Integer;
      published
        property Name: string read FName write FName;
        property DataType: TFieldType read FDataType write FDataType default ftUnknown;
        property ParamType: TParamType read FParamType write FParamType default ptUnknown;
        property Size: Integer read FSize write FSize default 0;
        property Value: Variant read FValue write FValue;
      end;

      TFDParams = class(TCollection)
      private
        function GetItem(Index: Integer): TFDParam;
      public
        property Items[Index: Integer]: TFDParam read GetItem; default;
      end;

      TFDQuery = class(TComponent)
      private
        FParams: TFDParams;
      published
        property Params: TFDParams read FParams write FParams stored False;
      end;

    implementation

    function TFDParams.GetItem(Index: Integer): TFDParam;
    begin
      Result := TFDParam(inherited GetItem(Index));
    end;

    end.
    ''';
  PAR_PAS = '''
    unit ParDM;

    interface

    uses
      System.Classes, BdeStub;

    type
      TParDM = class(TDataModule)
        qry: TQuery;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  PAR_DFM = '''
    object ParDM: TParDM
      object qry: TQuery
        ParamData = <
          item
            DataType = ftString
            Name = 'CODE'
            ParamType = ptInput
            Value = 'ab'
          end
          item
            DataType = ftInteger
            Name = 'ID'
            ParamType = ptInput
            Value = 7
          end
          item
            DataType = ftFloat
            Name = 'RATE'
            ParamType = ptInputOutput
          end>
      end
    end
    ''';
  PAR_RULES = '''
    #convert BdeStub.TQuery -> FdStub.TFDQuery, FdStub
    #link Params.Items.Name <- Params.Items.Name
    #link Params.Items.DataType <- Params.Items.DataType
    #link Params.Items.ParamType <- Params.Items.ParamType
    #link Params.Items.Value <- Params.Items.Value
    ''';

/// <summary>The text of `  object Name ... end` at two-space indent ('' when absent).</summary>
function BlockOf(const pText, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^  object ' + pName + '\b.*?^  end\r?$');
  Result:= (if M.Success then M.Value else '');
end;

/// <summary>Number of lines (of an array) matching a pattern.</summary>
function CountRx(const pStrs: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in pStrs do
    if C4Rx(S, pPattern) then
      Inc(Result);
end;

/// <summary>Number of lines (of an array) equal to a text.</summary>
function CountEq(const pStrs: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var S: string in pStrs do
    if S = pText then
      Inc(Result);
end;

procedure TDLT2c4SemanticsControlsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4semctl');
  try
    Fx.Put('LibS.pas', LIB_S);
    Fx.Put('LibM.pas', LIB_M);
    Fx.Put('LibT.pas', LIB_T);
    Fx.Put('ScopeDM.pas', SCOPE_PAS);
    Fx.Put('ScopeDM.dfm', SCOPE_DFM);
    Fx.Put('scope.rules', SCOPE_RULES);
    Fx.Put('BdeStub.pas', BDE_STUB);
    Fx.Put('FdStub.pas', FD_STUB);
    Fx.Put('ParDM.pas', PAR_PAS);
    Fx.Put('ParDM.dfm', PAR_DFM);
    Fx.Put('par.rules', PAR_RULES);
    var R: TC4Res:= Fx.Index;
    FRec.Add('V', (R.Code = 0) and TFile.Exists(Fx.Db), R.Out);
    var Checker: string:= TC4Fx.CheckerExe('DfmLoadCheck', 'System');
    FRec.Add('Vchk', Checker <> '');
    var Loader: string:= TC4Fx.CheckerExe('FireDacLoad', 'System;Winapi;System.Win;Data;Vcl');
    FRec.Add('Vfd', Loader <> '');

    // ---- F4: the real FireDAC load
    var Ap: TC4Res:= Fx.Apply(Fx.P('ParDM.pas'), Fx.P('par.rules'), ['--apply', '--no-backup']);
    FRec.Add('F4-0', Ap.Code = 0, Ap.Out);
    var Fd: TArray<string>:= TC4Fx.CheckerRun(Loader, [Fx.P('ParDM.dfm')]);
    var FdTxt: string:= string.Join(' | ', Fd);
    FRec.Add('F4-1', (CountRx(Fd, '^FAIL ') = 0) and (CountRx(Fd, '^DONE ParDM\.dfm errors=0') = 1), FdTxt);
    FRec.Add('F4-2', CountEq(Fd, 'PARAMS ParDM.dfm qry 3') = 1, FdTxt);
    FRec.Add('F4-3', CountEq(Fd, 'PARAM ParDM.dfm qry 0 Name=CODE DataType=ftString ParamType=ptInput Value=ab') = 1, FdTxt);
    FRec.Add('F4-4', CountEq(Fd, 'PARAM ParDM.dfm qry 1 Name=ID DataType=ftInteger ParamType=ptInput Value=7') = 1, FdTxt);
    FRec.Add('F4-5', CountEq(Fd, 'PARAM ParDM.dfm qry 2 Name=RATE DataType=ftFloat ParamType=ptInputOutput Value=') = 1, FdTxt);
    // Positive control: the same file with one item member TFDParam does not have.
    var Bad: string:= TRegEx.Replace(TFile.ReadAllText(Fx.P('ParDM.dfm')), '(?m)^(\s+)Name = ''ID''\r?$', '$1Name = ''ID''' + #13#10 + '$1Bogus = 1');
    Fx.Put('ParBad.dfm', Bad);
    var Fdb: TArray<string>:= TC4Fx.CheckerRun(Loader, [Fx.P('ParBad.dfm')]);
    FRec.Add('F4-6', CountRx(Fdb, '^FAIL ParBad\.dfm: .*Bogus') >= 1, string.Join(' | ', Fdb));

    // ---- F1 / F6 / F2 on ScopeDM
    R:= Fx.Apply(Fx.P('ScopeDM.pas'), Fx.P('scope.rules'), ['--format', 'json']);
    var J: TJSONValue:= R.J;
    FRec.Add('S0', (J <> nil) and C4IsTrue(J, 'ok'), R.Out);
    Ap:= Fx.Apply(Fx.P('ScopeDM.pas'), Fx.P('scope.rules'), ['--apply', '--no-backup']);
    FRec.Add('S1', Ap.Code = 0, Ap.Out);
    var T: string:= TFile.ReadAllText(Fx.P('ScopeDM.dfm'));
    var Ps: string:= TFile.ReadAllText(Fx.P('ScopeDM.pas'));
    var BDb: string:= BlockOf(T, 'db');
    var BTbl: string:= BlockOf(T, 'tbl');
    var BLbl: string:= BlockOf(T, 'lbl');
    var BLbn: string:= BlockOf(T, 'lbn');
    var BFa: string:= BlockOf(T, 'fa');
    var BFg: string:= BlockOf(T, 'fg');
    var Notes: TArray<string>:= C4Strs(J, 'reemit_notes');
    var NotesTxt: string:= string.Join(' | ', Notes);

    FRec.Add('F1a-db', C4Rx(BDb, '(?m)^\s+Kind = gkMan\r?$'), BDb);
    FRec.Add('F1a-tbl', C4Rx(BTbl, 'object tbl: TDstTbl') and not C4Rx(BTbl, 'Kind'), BTbl);
    FRec.Add('F1b', C4Rx(BDb, '(?m)^\s+Remark = ''dh''\r?$') and C4Rx(BTbl, '(?m)^\s+Remark = ''th''\r?$'), BDb + BTbl);
    FRec.Add('F1cd', (Length(C4Kinds(J, 'access-site-rewritten')) = 2) and C4Rx(Ps, 'db\.Remark := ''x'';') and C4Rx(Ps, 'tbl\.Remark := ''y'';') and
      not C4Rx(Ps, '\.Hint'), Ps);

    FRec.Add('F6a', (C4Cnt(BLbl, '(?m)^\s+Left = ') = 1) and (C4Cnt(BLbl, '(?m)^\s+Top = ') = 1) and C4Rx(BLbl, '(?m)^\s+Left = 5\r?$') and
      C4Rx(BLbl, '(?m)^\s+Top = 6\r?$'), BLbl);
    FRec.Add('F6b', C4Rx(BLbn, 'Caption = ''b''') and (C4Cnt(BLbn, '(?m)^\s+Left = ') = 0) and (C4Cnt(BLbn, '(?m)^\s+Top = ') = 0), BLbn);
    var NUnl: Integer:= 0;
    for var U: TJSONObject in C4Objs(J, 'unlinked') do
      if (C4Str(U, 'from_type') = 'TSrcLblN') and ((C4Str(U, 'path') = 'Left') or (C4Str(U, 'path') = 'Top')) then
        Inc(NUnl);
    FRec.Add('F6c', NUnl = 2, R.Out);
    FRec.Add('F6d', (C4Cnt(BDb, '(?m)^\s+Left = ') = 1) and (C4Cnt(BDb, '(?m)^\s+Top = ') = 1) and C4Rx(BDb, 'Left = 10') and C4Rx(BDb, 'Top = 20'), BDb);

    FRec.Add('F2a', C4Rx(BFa, 'object fa: TDstAuto2') and not C4Rx(BFa, 'Gen ='), BFa);
    FRec.Add('F2b', CountRx(Notes, '^fa: 1 resolved default\(s\) not written -- Gen: TDstAuto2 redeclares') = 1, NotesTxt);
    FRec.Add('G1', C4Rx(BFg, 'object fg: TDstG') and not C4Rx(BFg, 'Gen =') and
      (CountRx(Notes, '^fg: 1 resolved default\(s\) not written -- Gen: TDstG redeclares') = 1), BFg + ' || ' + NotesTxt);

    var Fails: Integer:= CountRx(TC4Fx.CheckerRun(Checker, [Fx.P('ScopeDM.dfm'), Fx.P('ParDM.dfm')]), '^FAIL ');
    FRec.Add('L', Fails = 0, 'the converted .dfm does not LOAD: ' + IntToStr(Fails) + ' FAIL line(s)');

    var Cl: string:= Fx.Compile('P', ['LibS', 'LibM', 'LibT', 'BdeStub', 'FdStub', 'ScopeDM', 'ParDM']);  // dl:ok duplicate-code@8ca3 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    var ErrTxt: string:= '';
    var ErrN: Integer:= 0;
    for var Ln: string in Cl.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(Ln, 'Error|Fatal') then
      begin
        Inc(ErrN);
        ErrTxt:= ErrTxt + Ln + ' | ';
      end;
    FRec.Add('C', Cl.Contains('BUILD_EXITCODE=0') and (ErrN = 0), ErrTxt);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4SemanticsControlsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4SemanticsControlsTest.SemanticsControlsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('SemanticsControlsCheck', ['V', 'Vchk', 'Vfd', 'F4-0', 'F4-1', 'F4-2', 'F4-3', 'F4-4', 'F4-5', 'F4-6', 'S0', 'S1', 'F1a-db',
    'F1a-tbl', 'F1b', 'F1cd', 'F6a', 'F6b', 'F6c', 'F6d', 'F2a', 'F2b', 'G1', 'L', 'C']);
  TDUnitX.RegisterTestFixture(TDLT2c4SemanticsControlsTest);

end.
