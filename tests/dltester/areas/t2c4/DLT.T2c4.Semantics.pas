unit DLT.T2c4.Semantics;

/// <summary>`convert-apply` semantics: a block's #ignore does not leak into another block (F1), the target's redeclared
/// default wins and is REPORTED (F2), Left/Top and ParamData items are carried (F6, F4), .pas access sites use their OWN
/// block's #link (F5), the converted units compile with dcc64 and the .dfm files LOAD through Delphi's own reader, and
/// convert-validate says when it only parsed.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_semantics.ps1 (26 checks -> 26 tests, same expectations; the fixture is
/// written fresh into a scratch folder; the dcc64 compile and the DfmLoadCheck checker are built through TC4Fx). The runs
/// happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_semantics.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4SemanticsTest = class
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
    procedure SemanticsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2a1;

const
  LIB_S = '''
    unit LibS;

    interface

    uses
      System.Classes;

    type
      TGenKind  = (gkNone, gkAuto, gkMan);
      TFlagKind = (fa, fb);
      TFlagSet  = set of TFlagKind;
      TPKind    = (pkUnknown, pkInput, pkOutput);

      TOpts = class(TPersistent)
      private
        FReadOnly: Boolean;
      published
        property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
      end;

      TSrcDb = class(TComponent)
      private
        FReadOnly: Boolean;
        FHost    : string;
      published
        property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
        property Host: string read FHost write FHost;
      end;

      TSrcTbl = class(TComponent)
      private
        FReadOnly: Boolean;
        FNote    : string;
      published
        property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
        property Note: string read FNote write FNote;
      end;

      TBaseFld = class(TComponent)
      private
        FReadOnly: Boolean;
        FGen     : TGenKind;
        FFlags   : TFlagSet;
        FLevel   : Integer;
      published
        property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
        property Gen: TGenKind read FGen write FGen default gkNone;
        property Flags: TFlagSet read FFlags write FFlags default [fa, fb];
        property Level: Integer read FLevel write FLevel default 3;
      end;

      TSrcAuto = class(TBaseFld)
      end;

      TSrcOwn = class(TBaseFld)
      published
        property Gen default gkMan;
      end;

      TSrcParam = class(TCollectionItem)
      private
        FName : string;
        FKind : TPKind;
        FValue: Variant;
        FSize : Integer;
      published
        property Name: string read FName write FName;
        property ParamType: TPKind read FKind write FKind default pkUnknown;
        property Value: Variant read FValue write FValue;
        property Size: Integer read FSize write FSize default 0;
      end;

      TSrcParams = class(TCollection)
      private
        function GetItem(Index: Integer): TSrcParam;
      public
        property Items[Index: Integer]: TSrcParam read GetItem; default;
      end;

      TSrcQry = class(TComponent)
      private
        FParams: TSrcParams;
        FSQL   : string;
      published
        property Params: TSrcParams read FParams write FParams stored False;
        property SQL: string read FSQL write FSQL;
      end;

    implementation

    function TSrcParams.GetItem(Index: Integer): TSrcParam;
    begin
      Result := TSrcParam(inherited GetItem(Index));
    end;

    end.
    ''';
  LIB_T = '''
    unit LibT;

    interface

    uses
      System.Classes, LibS;

    type
      TDstConn = class(TComponent)
      private
        FHost  : string;
        FLocked: Boolean;
      published
        property Host: string read FHost write FHost;
        property Locked: Boolean read FLocked write FLocked default False;
      end;

      TDstTbl = class(TComponent)
      private
        FOpts  : TOpts;
        FNote  : string;
        FFrozen: Boolean;
      published
        property UpdateOptions: TOpts read FOpts write FOpts;
        property Note: string read FNote write FNote;
        property Frozen: Boolean read FFrozen write FFrozen default False;
      end;

      TDstAuto = class(TBaseFld)
      published
        property Gen default gkAuto;
        property Flags default [fa];
      end;

      TDstParam = class(TCollectionItem)
      private
        FName : string;
        FKind : TPKind;
        FValue: Variant;
      published
        property Name: string read FName write FName;
        property Kind: TPKind read FKind write FKind default pkUnknown;
        property Value: Variant read FValue write FValue;
      end;

      TDstParams = class(TCollection)
      private
        function GetItem(Index: Integer): TDstParam;
      public
        property Items[Index: Integer]: TDstParam read GetItem; default;
      end;

      TDstQry = class(TComponent)
      private
        FParams: TDstParams;
        FSQL   : string;
      published
        property Params: TDstParams read FParams write FParams stored False;
        property SQL: string read FSQL write FSQL;
      end;

    implementation

    function TDstParams.GetItem(Index: Integer): TDstParam;
    begin
      Result := TDstParam(inherited GetItem(Index));
    end;

    end.
    ''';
  SEM_PAS = '''
    unit SemDM;

    interface

    uses
      System.Classes, LibS;

    type
      TSemDM = class(TDataModule)
        db: TSrcDb;
        tbl: TSrcTbl;
        fldA: TSrcAuto;
        fldO: TSrcOwn;
        qry: TSrcQry;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  SEM_DFM = '''
    object SemDM: TSemDM
      object db: TSrcDb
        ReadOnly = True
        Host = 'h'
        Left = 24
        Top = 16
      end
      object tbl: TSrcTbl
        ReadOnly = True
        Note = 'n'
        Left = 120
        Top = 16
      end
      object fldA: TSrcAuto
        ReadOnly = True
      end
      object fldO: TSrcOwn
        ReadOnly = True
      end
      object qry: TSrcQry
        SQL = 'select 1'
        ParamData = <
          item
            Name = 'ID'
            ParamType = pkInput
            Value = 0
          end
          item
            Name = 'CODE'
            ParamType = pkInput
            Size = 4
            Value = 'ab'
          end>
        Left = 200
        Top = 64
      end
    end
    ''';
  // Block order is load-bearing: the TSrcDb block's #ignore ReadOnly comes FIRST, then two blocks that #link ReadOnly to DIFFERENT targets.
  SEM_RULES = '''
    #convert LibS.TSrcDb -> LibT.TDstConn, LibT
    #link Host <- Host
    #ignore ReadOnly

    #convert LibS.TSrcTbl -> LibT.TDstTbl, LibT
    #link UpdateOptions.ReadOnly <- ReadOnly
    #ignore Note

    #convert LibS.TSrcAuto -> LibT.TDstAuto, LibT
    #link ReadOnly <- ReadOnly
    #link Gen <- Gen
    #link Flags <- Flags
    #link Level <- Level

    #convert LibS.TSrcOwn -> LibT.TDstAuto, LibT
    #link ReadOnly <- ReadOnly
    #link Gen <- Gen

    #convert LibS.TSrcQry -> LibT.TDstQry, LibT
    #link SQL <- SQL
    #link Params.Items.Name <- Params.Items.Name
    #link Params.Items.Kind <- Params.Items.ParamType
    #link Params.Items.Value <- Params.Items.Value
    ''';
  // F5 (.pas access sites): two blocks link the SAME source path (ReadOnly) to DIFFERENT targets.
  SITE_PAS = '''
    unit SiteDM;

    interface

    uses
      System.Classes, LibS;

    type
      TSiteDM = class(TDataModule)
        db: TSrcDb;
        tbl: TSrcTbl;
      public
        procedure Lock;
      end;

    implementation

    {$R *.dfm}

    procedure TSiteDM.Lock;
    begin
      db.ReadOnly := True;
      tbl.ReadOnly := True;
    end;

    end.
    ''';
  SITE_DFM = '''
    object SiteDM: TSiteDM
      object db: TSrcDb
        Host = 'h'
      end
      object tbl: TSrcTbl
        Note = 'n'
      end
    end
    ''';
  SITE_RULES = '''
    #convert LibS.TSrcDb -> LibT.TDstConn, LibT
    #link Host <- Host
    #link Locked <- ReadOnly

    #convert LibS.TSrcTbl -> LibT.TDstTbl, LibT
    #link Frozen <- ReadOnly
    #ignore Note
    ''';

/// <summary>The text of `  object Name ... end` at two-space indent ('' when absent).</summary>
function BlockOf(const pText, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^  object ' + pName + '\b.*?^  end\r?$');
  Result:= (if M.Success then M.Value else '');
end;

/// <summary>Number of strings (of an array) matching a pattern.</summary>
function CountRx(const pStrs: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in pStrs do
    if C4Rx(S, pPattern) then
      Inc(Result);
end;

procedure TDLT2c4SemanticsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4semantics');
  try
    Fx.Put('LibS.pas', LIB_S);
    Fx.Put('LibT.pas', LIB_T);
    Fx.Put('SemDM.pas', SEM_PAS);
    Fx.Put('SemDM.dfm', SEM_DFM);
    Fx.Put('sem.rules', SEM_RULES);
    Fx.Put('SiteDM.pas', SITE_PAS);
    Fx.Put('SiteDM.dfm', SITE_DFM);
    Fx.Put('sites.rules', SITE_RULES);
    var R: TC4Res:= Fx.Index;
    FRec.Add('V', (R.Code = 0) and TFile.Exists(Fx.Db), R.Out);
    var Checker: string:= TC4Fx.CheckerExe('DfmLoadCheck', 'System');
    FRec.Add('Vchk', Checker <> '');

    R:= Fx.Apply(Fx.P('SemDM.pas'), Fx.P('sem.rules'), ['--format', 'json']);
    var J: TJSONValue:= R.J;
    FRec.Add('A0', J <> nil, R.Out);
    var Ap: TC4Res:= Fx.Apply(Fx.P('SemDM.pas'), Fx.P('sem.rules'), ['--apply', '--no-backup']);
    FRec.Add('A1', Ap.Code = 0, Ap.Out);
    var T: string:= TFile.ReadAllText(Fx.P('SemDM.dfm'));
    var BDb: string:= BlockOf(T, 'db');
    var BTbl: string:= BlockOf(T, 'tbl');
    var BA: string:= BlockOf(T, 'fldA');
    var BO: string:= BlockOf(T, 'fldO');
    var BQ: string:= BlockOf(T, 'qry');
    var Warn: TArray<string>:= C4Strs(J, 'warnings');
    var Notes: TArray<string>:= C4Strs(J, 'reemit_notes');

    // ---- F1
    FRec.Add('F1a', C4Rx(BDb, 'object db: TDstConn') and not C4Rx(BDb, 'ReadOnly'), BDb);
    FRec.Add('F1b', C4Rx(BTbl, '(?m)^\s+UpdateOptions\.ReadOnly = True\r?$'), BTbl);
    FRec.Add('F1c', C4Rx(BA, '(?m)^\s+ReadOnly = True\r?$') and not C4Rx(BA, 'UpdateOptions'), BA);
    FRec.Add('F1d', not C4Rx(BTbl, 'Note') and (CountRx(Warn, 'ReadOnly') = 0), string.Join(' | ', Warn) + ' || ' + BTbl);
    // ---- F2
    FRec.Add('F2a', not C4Rx(BA, 'Gen =') and not C4Rx(BA, 'Flags ='), BA);
    FRec.Add('F2b', C4Rx(BA, '(?m)^\s+Level = 3\r?$'), BA);
    FRec.Add('F2c', C4Rx(BO, '(?m)^\s+Gen = gkMan\r?$'), BO);
    FRec.Add('F2d', CountRx(Notes, '^fldA: .*Gen.*Flags|^fldA: .*Flags.*Gen') = 1, string.Join(' | ', Notes));
    // ---- F6
    FRec.Add('F6a', C4Rx(BDb, '(?m)^\s+Left = 24\r?$') and C4Rx(BDb, '(?m)^\s+Top = 16\r?$') and C4Rx(BTbl, '(?m)^\s+Left = 120\r?$') and
      C4Rx(BQ, '(?m)^\s+Left = 200\r?$') and C4Rx(BQ, '(?m)^\s+Top = 64\r?$'), BDb + BTbl + BQ);
    var Unl: TArray<string>:= C4Strs(J, 'unlinked');
    FRec.Add('F6b', CountRx(Unl, '\bLeft\b|\bTop\b') = 0, string.Join(' | ', Unl));
    // ---- F4
    FRec.Add('F4a', C4Rx(BQ, 'ParamData = <') and C4Rx(BQ, 'Name = ''ID''') and C4Rx(BQ, 'Name = ''CODE''') and C4Rx(BQ, 'Value = ''ab''') and C4Rx(BQ, 'Value = 0'), BQ);
    FRec.Add('F4b', (C4Cnt(BQ, '(?mi)^\s+Kind = pkInput\r?$') = 2) and not C4Rx(BQ, 'ParamType'), BQ);
    FRec.Add('F4c', not C4Rx(BQ, 'Size ='), BQ);
    FRec.Add('F4d', CountRx(Notes + Warn, 'ParamData item 2 \(CODE\): Size = 4 not carried') >= 1, string.Join(' | ', Notes + Warn));
    FRec.Add('F4e', CountRx(Unl, 'ParamData') = 0, string.Join(' | ', Unl));

    // ---- F5: .pas access sites use their own block's #link
    R:= Fx.Apply(Fx.P('SiteDM.pas'), Fx.P('sites.rules'), ['--format', 'json']);
    var NDb, NTbl, NAll: Integer;
    NDb:= 0;
    NTbl:= 0;
    NAll:= 0;
    for var It: TJSONObject in C4Kinds(R.J, 'access-site-rewritten') do
    begin
      Inc(NAll);
      if SameText(C4Str(It, 'instance'), 'db') then
        Inc(NDb);
      if SameText(C4Str(It, 'instance'), 'tbl') then
        Inc(NTbl);
    end;
    FRec.Add('F5a', (NAll = 2) and (NDb = 1) and (NTbl = 1), R.Out);
    Ap:= Fx.Apply(Fx.P('SiteDM.pas'), Fx.P('sites.rules'), ['--apply', '--no-backup']);
    var Ps: string:= TFile.ReadAllText(Fx.P('SiteDM.pas'));
    FRec.Add('F5b', (Ap.Code = 0) and C4Rx(Ps, 'db\.Locked := True;') and C4Rx(Ps, 'tbl\.Frozen := True;') and not C4Rx(Ps, 'ReadOnly'), Ap.Out + #10 + Ps);
    var Cl: string:= Fx.Compile('P', ['LibS', 'LibT', 'SemDM', 'SiteDM']);
    var ErrTxt: string:= '';
    var ErrN: Integer:= 0;
    for var L: string in Cl.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(L, 'Error|Fatal') then
      begin
        Inc(ErrN);
        ErrTxt:= ErrTxt + L + ' | ';
      end;
    FRec.Add('F5c', Cl.Contains('BUILD_EXITCODE=0') and (ErrN = 0), ErrTxt);

    // ---- convert-validate says when it only parsed
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('sites.rules'), '--db', Fx.Db]);
    FRec.Add('V1', C4Rx(R.Out, '(?m)^OK\r?$') and C4Rx(R.Out, 'NOTE: --from and --to not both given -- the book was PARSED only'), R.Out);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('sites.rules'), '--from', 'LibS.TSrcDb', '--to', 'LibT.TDstConn', '--db', Fx.Db]);
    FRec.Add('V2', not TRegEx.IsMatch(R.Out, 'NOTE: --from and --to'), R.Out);

    // ---- load
    var Fails: Integer:= CountRx(TC4Fx.CheckerRun(Checker, [Fx.P('SemDM.dfm'), Fx.P('SiteDM.dfm')]), '^FAIL ');
    FRec.Add('L', Fails = 0, 'the converted .dfm does not LOAD: ' + IntToStr(Fails) + ' FAIL line(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4SemanticsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4SemanticsTest.SemanticsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('SemanticsCheck', ['V', 'Vchk', 'A0', 'A1', 'F1a', 'F1b', 'F1c', 'F1d', 'F2a', 'F2b', 'F2c', 'F2d', 'F6a', 'F6b',
    'F4a', 'F4b', 'F4c', 'F4d', 'F4e', 'F5a', 'F5b', 'F5c', 'V1', 'V2', 'L']);
  TDUnitX.RegisterTestFixture(TDLT2c4SemanticsTest);

end.