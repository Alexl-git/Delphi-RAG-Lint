unit DLT.T4e6.ConvertApplyInheritedRetype;

/// <summary>Twin of run_convert_apply_inherited_retype.ps1: C8 engine items N2 / N2a (1.26.0). An inherited / inline .dfm
/// instance whose declaring ancestor already has the To type is RETYPED (keyword kept, absent property = inherited, no #default),
/// code access sites on a converted ancestor's field are rewritten (action code), --only / batch / scope / nested / placement /
/// shapes / stale-site behaviour, the resolver-freshness refusal, the .dfm LOAD guard, the unconverted-ancestor code entry, the
/// info capabilities, and a dcc64 compile of the converted descendants.</summary>
/// <remarks>The fixture is written fresh into a TT4e6Fx scratch folder and indexed into a scratch --db there. FIXDCC: the
/// DfmLoadCheck helper (LOAD1) is built with TT4e6.GatedBat and the G1 compile runs through TT4eDcc.Dcc64, both in the scratch
/// folder. K1-K4 age the resolver stamp of a scratch DB copy with FireDAC SQLite (the runner's Invoke-DlSqlite). Ids are the
/// runner's short check ids (V, A1 .. G1); the full check text is the failure detail.
/// 54 checks -> 54 tests (the runner's K0 records only a FAIL, when sqlite3.dll is missing; here that FAIL is booked on K1). Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_inherited_retype.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6ConvertApplyInheritedRetypeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes and indexes the fixture and runs the whole script once, in runner order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6ConvertApplyInheritedRetypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

const
  RULES = 'retype.rules';
  NS_G1 = '-NSSystem;Vcl;Winapi;System.Win';
  /// <summary>RChild.pas line of the first rcode code reference (A7).</summary>
  LINE_RCODE_CHILD = 22;
  /// <summary>RShapes.pas line of the with rbtn do (S2).</summary>
  LINE_WITH = 31;
  /// <summary>RShapes.pas line of the unbound rcode (S3).</summary>
  LINE_UNBOUND = 47;
  /// <summary>RUnconv.pas line of the ubtn code use (U1).</summary>
  LINE_UBTN = 19;
  /// <summary>Retyped instances of RChild: rbtn, rnest, fb (A8).</summary>
  RETYPED_CHILD = 3;
  ALL_IDS: array[0..53] of string = ('V', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10', 'A11', 'B1', 'B2', 'B3',
    'B4', 'B5', 'B6', 'B7', 'B8', 'B9', 'B10', 'C1', 'C2', 'C3', 'C4', 'D1', 'D2', 'D3', 'E1', 'H1', 'H2', 'H3', 'I1', 'I2', 'J1',
    'K1', 'K2', 'K3', 'K4', 'S1', 'S2', 'S3', 'S4', 'S5', 'S6', 'T1', 'LOAD1', 'U1', 'U2', 'U3', 'U4', 'F1', 'G1');

function Ids: TArray<string>;
begin
  Result:= nil;
  for var S: string in ALL_IDS do
    Result:= Result + [S];
end;

/// <summary>The runner's ApplyTo: convert-apply over one or more units, merged output, JSON parsed.</summary>
function ApplyTo(pFx: TT4e6Fx; const pUnits: array of string; const pRules: string; const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['convert-apply'];
  for var U: string in pUnits do
    A:= A + ['--unit', pFx.P(U)];
  A:= A + ['--rules', pFx.P(pRules), '--db', pFx.Db];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= pFx.Run(A);
end;

/// <summary>The runner's Inh: inherited[] entries whose name equals pName (case-insensitive, PowerShell -eq).</summary>
function Inh(pJ: TJSONValue; const pName: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'inherited') do
    if SameText(C4Str(O, 'name'), pName) then
      Result:= Result + [O];
end;

/// <summary>Number of inherited[] entries matching a name ('' = any), an action ('' = any) and a line (0 = any).</summary>
function InhCount(pJ: TJSONValue; const pName, pAction: string; pLine: Integer = 0; const pAncestor: string = ''): Integer;
begin
  Result:= 0;
  for var O: TJSONObject in C4Objs(pJ, 'inherited') do
    if ((pName = '') or SameText(C4Str(O, 'name'), pName)) and ((pAction = '') or SameText(C4Str(O, 'action'), pAction)) and  // dl:ok boolean-expression-complexity@c623 -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
      ((pLine = 0) or (C4Int(O, 'line') = pLine)) and ((pAncestor = '') or SameText(C4Str(O, 'ancestor_unit'), pAncestor)) then
      Inc(Result);
end;

/// <summary>JSON text of objects (the runner's ConvertTo-Json -Compress detail).</summary>
function Dump(const pObjs: TArray<TJSONObject>): string;
begin
  var Parts: TArray<string>:= nil;
  for var O: TJSONObject in pObjs do
    Parts:= Parts + [O.ToJSON];
  Result:= string.Join('', Parts);
end;

/// <summary>True when a JSON field is the JSON literal false.</summary>
function IsFalse(pJ: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  Result:= (V is TJSONBool) and not TJSONBool(V).AsBoolean;
end;

/// <summary>Number of strings of a JSON array field matching a case-insensitive pattern.</summary>
function RxCount(pJ: TJSONValue; const pPath, pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in C4Strs(pJ, pPath) do
    if C4Rx(S, pPattern) then
      Inc(Result);
end;

/// <summary>Number of strings of a JSON array field equal (case-insensitive) to a text.</summary>
function EqCount(pJ: TJSONValue; const pPath, pText: string): Integer;
begin
  Result:= 0;
  for var S: string in C4Strs(pJ, pPath) do
    if SameText(S, pText) then
      Inc(Result);
end;

/// <summary>The runner's Block: the block text from its header line through its matching end (by indent), LF-joined.</summary>
function Block(const pText, pHeader: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= pText.Split([#13#10]);
  for var I: Integer:= 0 to High(Ls) do
    if SameText(Ls[I].Trim, pHeader) then
    begin
      var Ind: Integer:= Ls[I].Length - Ls[I].TrimLeft.Length;
      var K: Integer:= I + 1;
      while (K < Length(Ls)) and not ((Ls[K].Trim = 'end') and ((Ls[K].Length - Ls[K].TrimLeft.Length) = Ind)) do
        Inc(K);
      if K > High(Ls) then
        K:= High(Ls);
      Result:= string.Join(#10, Ls, I, K - I + 1);
      Exit;
    end;
end;

/// <summary>The runner's Invoke-DlSqlite for one statement on a scratch DB copy.</summary>
procedure SqlExec(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(pSql);
  finally
    C.Free;
  end;
end;

procedure WriteFixture(pFx: TT4e6Fx);  // dl:ok method-too-long@693e -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  pFx.Put('LibA.pas', '''
    unit LibA;

    interface

    uses
      System.Classes;

    type
      TSrcA = class(TComponent)
      private
        FCaption: string;
        FHint: string;
        FSize: Integer;
      published
        property Caption: string read FCaption write FCaption;
        property Hint: string read FHint write FHint;
        property Size: Integer read FSize write FSize default 3;
      end;

      TBox = class(TComponent)
      end;

      { a table and its field, for a retyped-inside-retyped block }
      TSrcT = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TSrcF = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''');
  pFx.Put('LibB.pas', '''
    unit LibB;

    interface

    uses
      System.Classes;

    type
      TDstB = class(TComponent)
      private
        FTitle: string;
        FHint: string;
        FSize: Integer;
        FColor: Integer;
      published
        property Title: string read FTitle write FTitle;
        property Hint: string read FHint write FHint;
        property Size: Integer read FSize write FSize;
        property Color: Integer read FColor write FColor;
      end;

      TDstT = class(TComponent)
      private
        FTitle: string;
      published
        property Title: string read FTitle write FTitle;
      end;

      TDstF = class(TComponent)
      private
        FTitle: string;
      published
        property Title: string read FTitle write FTitle;
      end;

    implementation

    end.
    ''');
  pFx.Put('RBase.pas', '''
    unit RBase;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, LibB;

    type
      TRBase = class(TForm)
        rbtn: TDstB;
        rpnl: TBox;
        rnest: TDstB;
        rcode: TDstB;
        ubtn: TSrcA;
      end;

    implementation

    {$R *.dfm}

    end.
    ''');
  pFx.Put('RBase.dfm', '''
    object RBase: TRBase
      object rbtn: TDstB
        Title = 'B'
        Size = 7
      end
      object rpnl: TBox
        object rnest: TDstB
          Title = 'N'
        end
      end
      object rcode: TDstB
        Title = 'C'
      end
      object ubtn: TSrcA
        Caption = 'U'
      end
    end
    ''');
  pFx.Put('RMid.pas', '''
    unit RMid;

    interface

    uses
      System.Classes, Vcl.Forms, RBase;

    type
      TRMid = class(TRBase)
      end;

    implementation

    {$R *.dfm}

    end.
    ''');
  pFx.Put('RMid.dfm', '''
    inherited RMid: TRMid
    end
    ''');
  pFx.Put('RFrame.pas', '''
    unit RFrame;

    interface

    uses
      System.Classes, Vcl.Forms, LibB;

    type
      TRFrame = class(TFrame)
        fb: TDstB;
      end;

    implementation

    {$R *.dfm}

    end.
    ''');
  pFx.Put('RFrame.dfm', '''
    object RFrame: TRFrame
      object fb: TDstB
        Title = 'F'
      end
    end
    ''');
  pFx.Put('RChild.pas', '''
    unit RChild;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid, RFrame;

    type
      TRChild = class(TRMid)
        own: TSrcA;
        frm: TRFrame;
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRChild.Touch;
    begin
      rbtn.Caption := 'x';
      rcode.Caption := 'y';
      own.Caption := 'z';
      ubtn.Caption := 'u';
      rnest.Hint := rbtn.Caption;
    end;

    end.
    ''');
  pFx.Put('RChild.dfm', '''
    inherited RChild: TRChild
      inherited rbtn: TSrcA
        Caption = 'child'
        Hint = 'h'
      end
      inherited rpnl: TBox
        inherited rnest: TSrcA
          Caption = 'n2'
        end
      end
      inherited ubtn: TSrcA
        Caption = 'u2'
      end
      object own: TSrcA
        Caption = 'own'
      end
      inline frm: TRFrame
        inherited fb: TSrcA
          Caption = 'f2'
        end
      end
    end
    ''');
  pFx.Put('RCode.pas', '''
    unit RCode;

    interface

    uses
      System.Classes, Vcl.Forms, RMid;

    type
      TRCode = class(TRMid)
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRCode.Touch;
    var
      S: string;
    begin
      S := rcode.Caption;
      rcode.Caption := S + '!';
    end;

    end.
    ''');
  pFx.Put('RCode.dfm', '''
    inherited RCode: TRCode
    end
    ''');
  pFx.Put('RShadow.pas', '''
    unit RShadow;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid;

    type
      TRShadow = class(TRMid)
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRShadow.Touch;
    var
      rcode: TSrcA;
    begin
      rcode := nil;
      if rcode <> nil then rcode.Caption := 'local';
    end;

    end.
    ''');
  pFx.Put('RShadow.dfm', '''
    inherited RShadow: TRShadow
    end
    ''');
  pFx.Put('RScope.pas', '''
    unit RScope;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid;

    type
      TRScope = class(TRMid)
        procedure Touch;
        procedure Other;
      end;

      THolder = class
        rbtn: TSrcA;
        procedure Use;
      end;

    implementation

    {$R *.dfm}

    procedure TRScope.Touch;
    begin
      rbtn.Caption := 'bound';
    end;

    procedure TRScope.Other;
    var
      rbtn: TSrcA;
    begin
      rbtn := nil;
      if rbtn <> nil then rbtn.Caption := 'local';
    end;

    procedure THolder.Use;
    begin
      rbtn.Caption := 'holder';
    end;

    end.
    ''');
  pFx.Put('RScope.dfm', '''
    inherited RScope: TRScope
      inherited rbtn: TSrcA
        Caption = 's'
      end
    end
    ''');
  pFx.Put('OScope.pas', '''
    unit OScope;

    interface

    uses
      System.Classes, Vcl.Forms, LibA;

    type
      TOScope = class(TForm)
        obtn: TSrcA;
        procedure Touch;
        procedure Other;
      end;

      TOHolder = class
        obtn: TSrcA;
        procedure Use;
      end;

    implementation

    {$R *.dfm}

    procedure TOScope.Touch;
    begin
      obtn.Caption := 'bound';
    end;

    procedure TOScope.Other;
    var
      obtn: TSrcA;
    begin
      obtn := nil;
      if obtn <> nil then obtn.Caption := 'local';
    end;

    procedure TOHolder.Use;
    begin
      obtn.Caption := 'holder';
    end;

    end.
    ''');
  pFx.Put('OScope.dfm', '''
    object OScope: TOScope
      object obtn: TSrcA
        Caption = 'o'
      end
    end
    ''');
  pFx.Put('RNBase.pas', '''
    unit RNBase;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, LibB;

    type
      TRNBase = class(TForm)
        nt: TDstT;
        ntF: TDstF;
      end;

    implementation

    {$R *.dfm}

    end.
    ''');
  pFx.Put('RNBase.dfm', '''
    object RNBase: TRNBase
      object nt: TDstT
        Title = 'T'
        object ntF: TDstF
          Title = 'F'
        end
      end
    end
    ''');
  pFx.Put('RNChild.pas', '''
    unit RNChild;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RNBase;

    type
      TRNChild = class(TRNBase)
      end;

    implementation

    {$R *.dfm}

    end.
    ''');
  pFx.Put('RNChild.dfm', '''
    inherited RNChild: TRNChild
      inherited nt: TSrcT
        Caption = 't2'
        inherited ntF: TSrcF
          Caption = 'f2'
        end
      end
    end
    ''');
  pFx.Put('nested.rules', '''
    #convert LibA.TSrcT -> LibB.TDstT, LibB
    #link Title <- Caption
    #convert LibA.TSrcF -> LibB.TDstF, LibB
    #link Title <- Caption
    ''');
  pFx.Put('RPlace.pas', '''
    unit RPlace;

    interface

    uses
      System.Classes, Vcl.Forms, RMid;

    type
      TRPlace = class(TRMid)
        procedure Touch;
      end;

    implementation

    uses
      System.SysUtils;

    {$R *.dfm}

    procedure TRPlace.Touch;
    begin
      rcode.Caption := IntToStr(1);
    end;

    end.
    ''');
  pFx.Put('RPlace.dfm', '''
    inherited RPlace: TRPlace
    end
    ''');
  pFx.Put('RShapes.pas', '''
    unit RShapes;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid;

    type
      TRShapes = class(TRMid)
        procedure SelfQ;
        procedure WithB;
        procedure Nested;
        procedure WithOther;
      end;

      TStranger = class
        procedure Use;
      end;

    implementation

    {$R *.dfm}

    procedure TRShapes.SelfQ;
    begin
      Self.rbtn.Caption := 'self';
    end;

    procedure TRShapes.WithB;
    begin
      with rbtn do
        Caption := 'with';
    end;

    procedure TRShapes.Nested;
      procedure Inner;
      begin
        rbtn.Caption := 'nested';
      end;
    begin
      Inner;
    end;

    procedure TRShapes.WithOther;
    begin
      with TObject.Create do
        rcode.Caption := 'withother';
    end;

    procedure TStranger.Use;
    begin
      rbtn.Caption := 'stranger';
    end;

    end.
    ''');
  pFx.Put('RShapes.dfm', '''
    inherited RShapes: TRShapes
      inherited rbtn: TSrcA
        Caption = 's'
      end
    end
    ''');
  pFx.Put('RStale.pas', '''
    unit RStale;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid;

    type
      TRStale = class(TRMid)
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRStale.Touch;
    var
      xbtn: TSrcA;
    begin
      xbtn := nil;
      xbtn.Caption := 'stale';
    end;

    end.
    ''');
  pFx.Put('RStale.dfm', '''
    inherited RStale: TRStale
      inherited rbtn: TSrcA
        Caption = 'st'
      end
    end
    ''');
  pFx.Put('RUnconv.pas', '''
    unit RUnconv;

    interface

    uses
      System.Classes, Vcl.Forms, RMid;

    type
      TRUnconv = class(TRMid)
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRUnconv.Touch;
    begin
      ubtn.Caption := 'u';
      rcode.Caption := 'c';
    end;

    end.
    ''');
  pFx.Put('RUnconv.dfm', '''
    inherited RUnconv: TRUnconv
    end
    ''');
  pFx.Put('RUnconv2.pas', '''
    unit RUnconv2;

    interface

    uses
      System.Classes, Vcl.Forms, RMid;

    type
      TRUnconv2 = class(TRMid)
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRUnconv2.Touch;
    begin
      ubtn.Caption := 'u';
    end;

    end.
    ''');
  pFx.Put('RUnconv2.dfm', '''
    inherited RUnconv2: TRUnconv2
      inherited ubtn: TSrcA
        Caption = 'u2'
      end
    end
    ''');
  pFx.Put(RULES, '''
    #convert LibA.TSrcA -> LibB.TDstB, LibB
    #link Title <- Caption
    #link Hint <- Hint
    #link Size <- Size
    #default Color = 5
    ''');
end;

procedure WriteChild2(pFx: TT4e6Fx);
begin
  pFx.Put('RChild2.pas', '''
    unit RChild2;

    interface

    uses
      System.Classes, Vcl.Forms, LibA, RMid;

    type
      TRChild2 = class(TRMid)
        own: TSrcA;
        procedure Touch;
      end;

    implementation

    {$R *.dfm}

    procedure TRChild2.Touch;
    begin
      rbtn.Caption := 'x';
      rcode.Caption := 'y';
      own.Caption := 'z';
    end;

    end.
    ''');
  pFx.Put('RChild2.dfm', '''
    inherited RChild2: TRChild2
      inherited rbtn: TSrcA
        Caption = 'child'
      end
      inherited rpnl: TBox
        inherited rnest: TSrcA
          Caption = 'n2'
        end
      end
      object own: TSrcA
        Caption = 'own'
      end
    end
    ''');
end;

/// <summary>A1-A11: RChild dry run, JSON.</summary>
procedure PartA(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var R: TC4Res:= ApplyTo(pFx, ['RChild.pas'], RULES, ['--format', 'json']);
  var J: TJSONValue:= R.J;
  pRec.Add('A1', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok'), 'RChild dry run: exit 0, ok | ' + R.Out);
  var Keys: string:= '';
  var All: TArray<TJSONObject>:= C4Objs(J, 'inherited');
  if Length(All) > 0 then
    for var Pr: TJSONPair in All[0] do
      Keys:= Keys + (if Keys = '' then '' else ',') + Pr.JsonString.Value;
  pRec.Add('A2', SameText(Keys, 'name,type,line,ancestor_unit,ancestor_state,reason,action'), 'inherited[] keys: ' + Keys);
  var B: TArray<TJSONObject>:= Inh(J, 'rbtn');
  pRec.Add('A3', (Length(B) = 1) and SameText(C4Str(B[0], 'ancestor_unit'), 'RBase') and SameText(C4Str(B[0], 'ancestor_state'), 'converted') and
    SameText(C4Str(B[0], 'action'), 'retyped') and SameText(C4Str(B[0], 'type'), 'TSrcA'), 'rbtn: ancestor RBase, converted, retyped | ' + Dump(B));
  var N: TArray<TJSONObject>:= Inh(J, 'rnest');
  pRec.Add('A4', (Length(N) = 1) and SameText(C4Str(N[0], 'action'), 'retyped'), 'nested rnest retyped | ' + Dump(N));
  var F: TArray<TJSONObject>:= Inh(J, 'fb');
  pRec.Add('A5', (Length(F) = 1) and SameText(C4Str(F[0], 'ancestor_unit'), 'RFrame') and SameText(C4Str(F[0], 'action'), 'retyped'),
    'inline frame child fb: ancestor RFrame, retyped | ' + Dump(F));
  var U: TArray<TJSONObject>:= Inh(J, 'ubtn');
  pRec.Add('A6', (Length(U) = 1) and SameText(C4Str(U[0], 'ancestor_state'), 'unconverted') and SameText(C4Str(U[0], 'action'), 'skipped'),
    'ubtn: unconverted, skipped | ' + Dump(U));
  var C: TArray<TJSONObject>:= Inh(J, 'rcode');
  pRec.Add('A7', (Length(C) = 1) and SameText(C4Str(C[0], 'action'), 'code') and SameText(C4Str(C[0], 'ancestor_unit'), 'RBase') and
    SameText(C4Str(C[0], 'ancestor_state'), 'converted') and (C4Int(C[0], 'line') = LINE_RCODE_CHILD), 'rcode: action code, RBase, converted, line 22 | ' + Dump(C));
  var Rk: TArray<TJSONObject>:= C4Kinds(J, 'inherited-instance-retyped');
  var NotConv: Integer:= 0;
  for var O: TJSONObject in Rk do
    if not SameText(C4Str(O, 'field'), 'converted') then
      Inc(NotConv);
  pRec.Add('A8', (Length(Rk) = RETYPED_CHILD) and (NotConv = 0), 'one inherited-instance-retyped per retyped instance | ' + Dump(Rk));
  var Sk: TArray<TJSONObject>:= C4Kinds(J, 'inherited-instance-skipped');
  pRec.Add('A9', (Length(Sk) = 1) and SameText(C4Str(Sk[0], 'instance'), 'ubtn'), 'inherited-instance-skipped only for ubtn | ' + Dump(Sk));
  var Sum: Integer:= C4Len(J, 'converted') + C4Len(J, 'access_sites') + C4Len(J, 'creator_sites') + C4Len(J, 'todos') +
    C4Len(J, 'reemit_notes') + C4Len(J, 'warnings');
  pRec.Add('A10', (J <> nil) and (C4Len(J, 'items') = Sum), 'items=' + C4Len(J, 'items').ToString + ' sum=' + Sum.ToString);
  pRec.Add('A11', Length(C4Kinds(J, 'field-decl-not-retyped')) = 0, 'no field-decl warning | ' + string.Join(' | ', C4Strs(J, 'warnings')));
end;

/// <summary>B1-B10: RChild --apply.</summary>
procedure PartB(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var R: TC4Res:= ApplyTo(pFx, ['RChild.pas'], RULES, ['--apply', '--no-backup']);
  var Dfm: string:= pFx.Text('RChild.dfm');
  var Pas: string:= pFx.Text('RChild.pas');
  pRec.Add('B1', R.Code = 0, '--apply exits 0 | ' + R.Out);
  var Bb: string:= Block(Dfm, 'inherited rbtn: TDstB');
  pRec.Add('B2', (Bb <> '') and C4Rx(Bb, 'Title = ''child''') and C4Rx(Bb, 'Hint = ''h'''), 'rbtn retyped, Title/Hint carried | ' + Dfm);
  pRec.Add('B3', (Bb <> '') and not C4Rx(Bb, 'Size =') and not C4Rx(Bb, 'Color ='), 'no resolved default, no #default | ' + Bb);
  var Nb: string:= Block(Dfm, 'inherited rnest: TDstB');
  pRec.Add('B4', C4Rx(Nb, 'Title = ''n2''') and C4Rx(Dfm, '(?m)^  inherited rpnl: TBox\r?$'), 'nested rnest retyped under rpnl | ' + Dfm);
  var Fbb: string:= Block(Dfm, 'inherited fb: TDstB');
  pRec.Add('B5', C4Rx(Fbb, 'Title = ''f2''') and C4Rx(Dfm, '(?m)^  inline frm: TRFrame\r?$'), 'inline frame kept, fb retyped | ' + Dfm);
  var Ob: string:= Block(Dfm, 'object own: TDstB');
  pRec.Add('B6', C4Rx(Ob, 'Title = ''own''') and C4Rx(Ob, 'Size = 3') and C4Rx(Ob, 'Color = 5'), 'own instance converts as before | ' + Ob);
  pRec.Add('B7', Dfm.Contains('  inherited ubtn: TSrcA'#13#10'    Caption = ''u2'''#13#10'  end'#13#10), 'ubtn byte-unchanged | ' + Dfm);
  pRec.Add('B8', C4Rx(Pas, 'rbtn\.Title := ''x'';') and C4Rx(Pas, 'rcode\.Title := ''y'';') and C4Rx(Pas, 'own\.Title := ''z'';') and
    C4Rx(Pas, 'rnest\.Hint := rbtn\.Title;'), 'code sites rewritten | ' + Pas);
  pRec.Add('B9', C4Rx(Pas, 'ubtn\.Caption := ''u'';'), 'ubtn.Caption untouched | ' + Pas);
  pRec.Add('B10', C4Rx(Pas, 'own: TDstB;') and C4Rx(Pas, 'System\.Classes, Vcl\.Forms, LibA, RMid, RFrame, LibB;'),
    'own field retyped, LibB in the interface uses | ' + Pas);
end;

/// <summary>C1-C4 (code-only descendant, shadowing local), D1-D3 (--only), E1 (batch).</summary>
procedure PartCDE(pRec: TC4Rec; pFx: TT4e6Fx);  // dl:ok cyclomatic-complexity@7dcd -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var R: TC4Res:= ApplyTo(pFx, ['RCode.pas'], RULES, ['--format', 'json']);
  var J: TJSONValue:= R.J;
  var C: TArray<TJSONObject>:= Inh(J, 'rcode');
  pRec.Add('C1', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok') and SameText(C4Str(J, 'component_part'), 'applied') and  // dl:ok boolean-expression-complexity@6aed -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    (Length(C) = 1) and SameText(C4Str(C[0], 'action'), 'code'), 'RCode: exit 0, ok, applied, rcode action code | ' + R.Out);
  pRec.Add('C2', C4Len(J, 'access_sites') = 2, 'two access sites | ' + string.Join(' | ', C4Strs(J, 'access_sites')));
  R:= ApplyTo(pFx, ['RCode.pas'], RULES, ['--apply', '--no-backup']);
  var T: string:= pFx.Text('RCode.pas');
  pRec.Add('C3', (R.Code = 0) and C4Rx(T, 'S := rcode\.Title;') and C4Rx(T, 'rcode\.Title := S \+ ''!'';') and C4Rx(T, '\bLibB\b'),
    R.Out + #10 + T);
  R:= ApplyTo(pFx, ['RShadow.pas'], RULES, ['--format', 'json']);
  J:= R.J;
  pRec.Add('C4', (R.Code = 1) and C4Rx(C4Str(J, 'error'), 'no convertible instances') and (J <> nil) and (C4Len(J, 'inherited') = 0) and
    (C4Len(J, 'access_sites') = 0), 'RShadow: a LOCAL rcode is not the field, exit 1 | ' + R.Out);
  // ---- --only
  WriteChild2(pFx);
  pFx.Index;
  R:= ApplyTo(pFx, ['RChild2.pas'], RULES, ['--only', 'rbtn', '--format', 'json']);
  J:= R.J;
  var I0: TArray<TJSONObject>:= C4Objs(J, 'inherited');
  pRec.Add('D1', (R.Code = 0) and (J <> nil) and (Length(I0) = 1) and SameText(C4Str(I0[0], 'name'), 'rbtn') and  // dl:ok boolean-expression-complexity@c388 -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    SameText(C4Str(I0[0], 'action'), 'retyped') and (C4Len(J, 'converted') = 1) and SameText(string.Join(',', C4Strs(J, 'only_matched')), 'rbtn'),
    '--only rbtn | ' + R.Out);
  var Sites: Integer:= C4Len(J, 'access_sites');
  pRec.Add('D2', (Sites = 1) and (Sites - RxCount(J, 'access_sites', '^rbtn\.') = 0), 'only rbtn site | ' + string.Join(' | ', C4Strs(J, 'access_sites')));
  R:= ApplyTo(pFx, ['RChild2.pas'], RULES, ['--only', 'rcode', '--format', 'json']);
  J:= R.J;
  I0:= C4Objs(J, 'inherited');
  pRec.Add('D3', (R.Code = 0) and (J <> nil) and (Length(I0) = 1) and SameText(C4Str(I0[0], 'action'), 'code') and  // dl:ok boolean-expression-complexity@1f19 -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    SameText(string.Join(',', C4Strs(J, 'only_matched')), 'rcode') and (C4Len(J, 'only_unmatched') = 0) and (C4Len(J, 'access_sites') = 1),
    '--only rcode | ' + R.Out);
  // ---- batch
  R:= ApplyTo(pFx, ['RChild2.pas', 'RCode.pas'], RULES, ['--format', 'json']);
  J:= R.J;
  var Units: TArray<TJSONObject>:= C4Objs(J, 'units');
  var U0: TJSONObject:= (if Length(Units) > 0 then Units[0] else nil);
  pRec.Add('E1', (R.Code = 0) and (J <> nil) and SameText(C4Str(J, 'schema'), 'apply-batch/1') and (U0 <> nil) and
    (InhCount(U0, '', 'retyped') = 2), 'batch RChild2 + RCode | ' + R.Out);
end;

/// <summary>H1-H3 (scope), I1-I2 (nested), J1 (placement).</summary>
procedure PartHIJ(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var R: TC4Res:= ApplyTo(pFx, ['RScope.pas'], RULES, ['--apply', '--no-backup']);
  var T: string:= pFx.Text('RScope.pas');
  pRec.Add('H1', (R.Code = 0) and C4Rx(T, 'rbtn\.Title := ''bound'';'), R.Out + #10 + T);
  pRec.Add('H2', C4Rx(T, 'if rbtn <> nil then rbtn\.Caption := ''local'';') and C4Rx(T, 'rbtn\.Caption := ''holder'';'), T);
  R:= ApplyTo(pFx, ['OScope.pas'], RULES, ['--apply', '--no-backup']);
  T:= pFx.Text('OScope.pas');
  pRec.Add('H3', (R.Code = 0) and C4Rx(T, 'obtn\.Title := ''bound'';') and C4Rx(T, 'obtn\.Caption := ''local'';') and  // dl:ok boolean-expression-complexity@6723 -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    C4Rx(T, 'obtn\.Caption := ''holder'';') and C4Rx(T, 'obtn: TDstB;') and C4Rx(T, '(?m)^    obtn: TSrcA;\r?$'), T);
  R:= ApplyTo(pFx, ['RNChild.pas'], 'nested.rules', ['--format', 'json']);
  pRec.Add('I1', (R.Code = 0) and (R.J <> nil) and (InhCount(R.J, '', 'retyped', 0, 'RNBase') = 2), 'nt and ntF retyped | ' + R.Out);
  R:= ApplyTo(pFx, ['RNChild.pas'], 'nested.rules', ['--apply', '--no-backup']);
  T:= pFx.Text('RNChild.dfm');
  pRec.Add('I2', (R.Code = 0) and T.Contains('  inherited nt: TDstT'#13#10'    Title = ''t2'''#13#10'    inherited ntF: TDstF'#13#10 +
    '      Title = ''f2'''#13#10'    end'#13#10'  end'#13#10) and (C4Cnt(T, 'ntF:') = 1) and not C4Rx(R.Out, 'refused'), R.Out + #10 + T);
  R:= ApplyTo(pFx, ['RPlace.pas'], RULES, ['--apply', '--no-backup']);
  T:= pFx.Text('RPlace.pas');
  pRec.Add('J1', (R.Code = 0) and T.Contains('uses'#13#10'  System.Classes, Vcl.Forms, RMid;'#13#10) and
    T.Contains('uses'#13#10'  System.SysUtils, LibB;'#13#10) and C4Rx(T, 'rcode\.Title := IntToStr\(1\);'), R.Out + #10 + T);
end;

/// <summary>K0 (only a FAIL is recorded, on K1) and K1-K4: a DB copy whose resolver stamp is aged (or removed) is refused; the current DB is not.</summary>
procedure PartK(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var Dll: string:= TPath.Combine(TPath.GetDirectoryName(TDLPaths.EngineExe), 'sqlite3.dll');
  if not TFile.Exists(Dll) then
  begin
    pRec.Add('K1', False, 'K0 missing: ' + Dll);
    TT4e6.NotReached(pRec, ['K2', 'K3', 'K4'], 0, 'the runner skips K1-K4 when sqlite3.dll is missing (K0 FAIL)');
    Exit;
  end;
  var Old: string:= pFx.P('old-resolver.sqlite');
  TFile.Copy(pFx.Db, Old, True);
  SqlExec(Old, 'UPDATE schema_meta SET value=''r=1.11.0-alpha;schema=23'' WHERE key=''resolver_fingerprint''');
  var Hp: TBytes:= pFx.Bytes('RScope.pas');
  var R: TC4Res:= pFx.Apply(pFx.P('RScope.pas'), pFx.P(RULES), ['--format', 'json'], Old);
  var Want: string:= Old + ': edges were derived by resolver 1.11.0-alpha; convert-apply needs 1.12.0-alpha or newer (bound field reads) ' +
    '-- re-derive first: drag-lint index <dir> --db "' + Old + '" --resolve-only';
  pRec.Add('K1', (R.Code = 1) and (R.J <> nil) and IsFalse(R.J, 'ok') and C4IsTrue(R.J, 'refused') and SameText(C4Str(R.J, 'reason'), Want),
    R.Out + #10'want: ' + Want);
  R:= pFx.Apply(pFx.P('RScope.pas'), pFx.P(RULES), ['--apply', '--no-backup'], Old);
  pRec.Add('K2', (R.Code = 1) and C4Rx(R.Out, '(?m)^REFUSED: .*edges were derived by resolver 1\.11\.0-alpha') and
    C4SameBytes(pFx.Bytes('RScope.pas'), Hp), R.Out);
  SqlExec(Old, 'DELETE FROM schema_meta WHERE key=''resolver_fingerprint''');
  R:= pFx.Apply(pFx.P('RScope.pas'), pFx.P(RULES), ['--format', 'json'], Old);
  pRec.Add('K3', (R.Code = 1) and (R.J <> nil) and C4IsTrue(R.J, 'refused') and C4Rx(C4Str(R.J, 'reason'), 'edges were derived by resolver \(none\)'),
    R.Out);
  R:= pFx.Apply(pFx.P('RScope.pas'), pFx.P(RULES), ['--format', 'json']);
  pRec.Add('K4', (R.J <> nil) and IsFalse(R.J, 'refused'), R.Out);
end;

/// <summary>S1-S6 (shapes) and T1 (a stale site).</summary>
procedure PartST(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var R: TC4Res:= ApplyTo(pFx, ['RShapes.pas'], RULES, ['--format', 'json']);
  var J: TJSONValue:= R.J;
  pRec.Add('S1', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok'), R.Out);
  var Warn: string:= string.Join(' | ', C4Strs(J, 'warnings'));
  var Unv31: Integer:= 0;
  for var O: TJSONObject in C4Kinds(J, 'access-site-unverified') do
    if C4Int(O, 'line') = LINE_WITH then
      Inc(Unv31);
  pRec.Add('S2', (RxCount(J, 'warnings', '^access site RShapes\.pas:31 with rbtn do \.\.\. not verified against the index -- not rewritten') = 1) and
    (Unv31 = 1), Warn);
  pRec.Add('S3', (EqCount(J, 'warnings', 'access site RShapes.pas:47 rcode not verified against the index -- not rewritten') = 1) and
    (InhCount(J, 'rcode', 'unverified', LINE_UNBOUND) = 1), Warn + #10 + Dump(C4Objs(J, 'inherited')));
  pRec.Add('S4', C4Int(J, 'access_sites_unverified') = 2, C4Str(J, 'access_sites_unverified'));
  R:= ApplyTo(pFx, ['RShapes.pas'], RULES, ['--apply', '--no-backup']);
  var T: string:= pFx.Text('RShapes.pas');
  pRec.Add('S5', (R.Code = 0) and C4Rx(T, 'Self\.rbtn\.Title := ''self'';') and C4Rx(T, 'rbtn\.Title := ''nested'';'), T);
  pRec.Add('S6', C4Rx(T, '    Caption := ''with'';') and C4Rx(T, 'rcode\.Caption := ''withother'';') and C4Rx(T, 'rbtn\.Caption := ''stranger'';'), T);
  // ---- STALE
  pFx.Put('RStale.pas', TRegEx.Replace(pFx.Text('RStale.pas'), '  xbtn\.Caption := ''stale'';', '  rbtn.Caption := ''stale'';', [roIgnoreCase]));
  R:= ApplyTo(pFx, ['RStale.pas'], RULES, ['--format', 'json']);
  J:= R.J;
  pRec.Add('T1', (R.Code = 0) and (J <> nil) and  // dl:ok boolean-expression-complexity@4134 -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    (EqCount(J, 'warnings', 'access site RStale.pas:22 rbtn.Caption not verified against the index -- not rewritten') = 1) and
    (Length(C4Kinds(J, 'access-site-unverified')) = 1) and (C4Int(J, 'access_sites_unverified') = 1) and (C4Len(J, 'access_sites') = 0), R.Out);
end;

/// <summary>LOAD1: every .dfm --apply wrote loads (DfmLoadCheck built under the gate in the scratch folder).</summary>
procedure PartLoad(pRec: TC4Rec; pFx: TT4e6Fx);  // dl:ok parameter-type-too-wide@6b5d -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var Dir: string:= pFx.P('dfmloadcheck');
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\tools\checkers\DfmLoadCheck.dpr'), TPath.Combine(Dir, 'DfmLoadCheck.dpr'), True);
  var Exe: string:= '';
  if TT4eDcc.Available then
  begin
    TT4e6.GatedBat(Dir, ['cd /d "' + Dir + '"', 'dcc64 -Q -B -NSSystem DfmLoadCheck.dpr']);
    if TFile.Exists(TPath.Combine(Dir, 'DfmLoadCheck.exe')) then
      Exe:= TPath.Combine(Dir, 'DfmLoadCheck.exe');
  end;
  var Fails: TArray<string>:= nil;
  for var L: string in TT4e6Fx.CheckerRun(Exe, [pFx.P('RChild.dfm'), pFx.P('RCode.dfm'), pFx.P('RScope.dfm'), pFx.P('OScope.dfm'),
    pFx.P('RNChild.dfm'), pFx.P('RPlace.dfm'), pFx.P('RShapes.dfm')]) do
    if C4Rx(L, '^FAIL ') then
      Fails:= Fails + [L];
  pRec.Add('LOAD1', Length(Fails) = 0, string.Join(' | ', Fails));
end;

/// <summary>U1-U4 (unconverted ancestor, code only) and F1 (info capability).</summary>
procedure PartUF(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var R: TC4Res:= ApplyTo(pFx, ['RUnconv.pas'], RULES, ['--format', 'json']);
  var J: TJSONValue:= R.J;
  var Uu: TArray<TJSONObject>:= Inh(J, 'ubtn');
  pRec.Add('U1', (R.Code = 0) and (Length(Uu) = 1) and SameText(C4Str(Uu[0], 'action'), 'skipped') and  // dl:ok boolean-expression-complexity@c80e -- REVIEWED 2026-12-06 DTEST4E t4e6: one Check expression of run_convert_apply_inherited_retype.ps1 kept 1:1
    SameText(C4Str(Uu[0], 'ancestor_state'), 'unconverted') and SameText(C4Str(Uu[0], 'reason'), 'ancestor not converted') and
    (C4Int(Uu[0], 'line') = LINE_UBTN) and SameText(C4Str(Uu[0], 'ancestor_unit'), 'RBase') and SameText(C4Str(Uu[0], 'type'), 'TSrcA'), R.Out);
  pRec.Add('U2', (InhCount(J, 'rcode', 'code') = 1) and (RxCount(J, 'access_sites', '^ubtn\.') = 0) and
    (RxCount(J, 'access_sites', '^rcode\.Caption -> rcode\.Title') = 1), R.Out);
  R:= ApplyTo(pFx, ['RUnconv2.pas'], RULES, ['--format', 'json']);
  J:= R.J;
  var Ub: TArray<TJSONObject>:= Inh(J, 'ubtn');
  pRec.Add('U3', (R.Code = 0) and (J <> nil) and (Length(Ub) = 1) and (C4Int(Ub[0], 'line') = 2), R.Out);
  pFx.OutOnly:= True;
  try
    R:= pFx.Run(['info', '--json']);
    pRec.Add('U4', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.inherited_code_unconverted'), R.Out);
    R:= pFx.Run(['info', '--json']);
    pRec.Add('F1', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.inherited_retype'), R.Out);
  finally
    pFx.OutOnly:= False;
  end;
end;

/// <summary>G1: the converted descendants compile with dcc64 (gated, private -E/-NU in the scratch folder).</summary>
procedure PartG(pRec: TC4Rec; pFx: TT4e6Fx);  // dl:ok parameter-type-too-wide@ca11 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  if not TT4eDcc.Available then
  begin
    pRec.Add('G1', False, 'missing: ' + T4E_RSVARS);
    Exit;
  end;
  pFx.Put('P.dpr', 'program P;'#10#10'uses'#10'  RChild, RCode, RShadow, RScope, OScope, RNChild, RPlace;'#10#10'begin'#10'end.'#10);
  var B: TDLProcResult:= TT4eDcc.Dcc64(pFx.Work, 'P.dpr', NS_G1);
  var Errs: TArray<string>:= nil;
  for var L: string in TT4e6.Lines(B.StdOut) do
    if C4Rx(L, 'Error|Fatal') then
      Errs:= Errs + [L];
  pRec.Add('G1', C4Rx(B.StdOut, 'BUILD_EXITCODE=0') and (Length(Errs) = 0), string.Join(' | ', Errs));
end;

procedure TDLT4e6ConvertApplyInheritedRetypeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TFile.Exists(TDLPaths.EngineExe) then
  begin
    TT4e6.NotReached(FRec, Ids, 0, 'FATAL: exe not found: ' + TDLPaths.EngineExe);
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6inhretype');
  try
    WriteFixture(Fx);
    var Ix: TC4Res:= Fx.Index;
    FRec.Add('V', (Ix.Code = 0) and TFile.Exists(Fx.Db), 'exit=' + Ix.Code.ToString + '; ' + Ix.Out);
    PartA(FRec, Fx);
    PartB(FRec, Fx);
    PartCDE(FRec, Fx);
    PartHIJ(FRec, Fx);
    PartK(FRec, Fx);
    PartST(FRec, Fx);
    PartLoad(FRec, Fx);
    PartUF(FRec, Fx);
    PartG(FRec, Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6ConvertApplyInheritedRetypeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6ConvertApplyInheritedRetypeTest.TT4e6ConvertApplyInheritedRetypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6ConvertApplyInheritedRetypeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6ConvertApplyInheritedRetypeTest);

end.
