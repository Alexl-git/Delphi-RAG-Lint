unit DLT.T2c4.PasUses;

/// <summary>`convert-apply` pas_uses[]: every member of a converted instance the .pas code uses gets a row with a status
/// (mapped, cast-refused, same-name, unmapped, global-dangling, not-rewritten), kind, visibility, declaring class and unit
/// and exact lines; ancestors in ANOTHER --db are walked; the From class comes through the UNIT'S SCOPE (same-named VCL/FMX
/// classes, last uses entry wins, a bare #convert is inferred from the .dfm, a qualified book settles it); text summary and
/// `--no-reconcile-uses` behave; the capabilities are advertised.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_pas_uses.ps1 (41 checks -> 41 tests, same expectations; the fixtures
/// are written fresh into a scratch folder; stdout only is read, as the runner does; line numbers asserted are those of the
/// fixture text below, which must not be reflowed). The runs happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_pas_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4PasUsesTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    function Run(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
    function J(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
    function CRun(const pUnit, pRules: string): TC4Res;
    procedure CForm(const pName, pUses: string);
  public
    /// <summary>Writes and indexes the fixtures and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure PasUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.T2a1;

const
  LIB_BASE = '''
    unit LibBase;

    interface

    uses
      Classes;

    type
      TPicBase = class(TComponent)
      private
        FTag2: Integer;
      public
        procedure Refresh(A: Integer; const B: string);
      published
        property Tag2: Integer read FTag2 write FTag2;
      end;

    implementation

    procedure TPicBase.Refresh(A: Integer; const B: string);
    begin
    end;

    end.
    ''';
  LIB_OLD = '''
    unit LibOld;

    interface

    uses
      Classes, LibBase;

    const
      OLD_MAX = 5;

    type
      TSrcPic = class(TPersistent)
      private
        FData: string;
      published
        property Data: string read FData write FData;
      end;

      TOldMid = class(TPicBase)
      public
        procedure MidOnly;
      end;

      TPicOld = class(TOldMid)
      private
        FPicture: TSrcPic;
        FCaption: string;
        FOnPaint: TNotifyEvent;
      public
        procedure DoOld(X: Integer);
        function OldOnly: Integer;
        const TypedK: Integer = 7;
      published
        property Picture: TSrcPic read FPicture write FPicture;
        property Caption: string read FCaption write FCaption;
        property OnPaint: TNotifyEvent read FOnPaint write FOnPaint;
      end;

    function OldGlobal(A: Integer): Integer;

    implementation

    procedure TOldMid.MidOnly;
    begin
    end;

    procedure TPicOld.DoOld(X: Integer);
    begin
    end;

    function TPicOld.OldOnly: Integer;
    begin
      Result:= 0;
    end;

    function OldGlobal(A: Integer): Integer;
    begin
      Result:= A;
    end;

    end.
    ''';
  LIB_NEW = '''
    unit LibNew;

    interface

    uses
      Classes, LibBase;

    type
      TDstGlyph = class(TPersistent)
      private
        FData: string;
      published
        property Data: string read FData write FData;
      end;

      TPicNew = class(TPicBase)
      private
        FGlyph: TDstGlyph;
        FCaption: string;
      published
        property Glyph: TDstGlyph read FGlyph write FGlyph;
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''';
  // F1Form: every status. Line numbers are asserted below -- keep the body as is.
  F1_PAS = '''
    unit F1Form;

    interface

    uses
      Classes, LibBase, LibOld;

    type
      TF1Form = class(TComponent)
        pic1: TPicOld;
        procedure Run;
      end;

    implementation

    {$R *.dfm}

    procedure TF1Form.Run;
    var
      N: Integer;
    begin
      pic1.Caption := 'x';
      pic1.Picture.Data := 'seed';
      pic1.Tag2 := 3;
      pic1.Refresh(1, 'two');
      pic1.DoOld(OLD_MAX);
      N := pic1.OldOnly;
      pic1.DoOld(N);
      N := OldGlobal(N);
      pic1.OnPaint := nil;
      pic1.MidOnly;
      N := pic1.TypedK;
    end;

    end.
    ''';
  E0_PAS = '''
    unit E0Form;

    interface

    uses
      Classes, LibBase, LibOld;

    type
      TE0Form = class(TComponent)
        pic1: TPicOld;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';

/// <summary>The first pas_uses row of an instance and member (nil when none).</summary>
function Row(pJ: TJSONValue; const pInst, pMember: string): TJSONObject;
begin
  Result:= nil;
  for var It: TJSONObject in C4Objs(pJ, 'pas_uses') do
    if SameText(C4Str(It, 'instance'), pInst) and SameText(C4Str(It, 'member'), pMember) then
      Exit(It);
end;

/// <summary>The lines of a row joined with a comma ('&lt;none&gt;' when the row is missing).</summary>
function Lines(pRow: TJSONObject): string;
begin
  Result:= (if pRow = nil then '<none>' else string.Join(',', C4Strs(pRow, 'lines')));
end;

/// <summary>Row rendered for a failure message.</summary>
function Show(pRow: TJSONAncestor): string;
begin
  Result:= (if pRow = nil then '<no row>' else pRow.ToString);
end;

/// <summary>A field equals a text (PowerShell -eq: case-insensitive, the field must be present).</summary>
function Eq(pRow: TJSONObject; const pKey, pValue: string): Boolean;
begin
  Result:= (pRow <> nil) and (pRow.FindValue(pKey) <> nil) and (pRow.FindValue(pKey) is not TJSONNull) and SameText(C4Str(pRow, pKey), pValue);
end;

/// <summary>True when a row resolved to the VCL TCustomLabel member of the given kind.</summary>
function IsVcl(pRow: TJSONObject; const pKind: string): Boolean;
begin
  Result:= Eq(pRow, 'resolution', 'resolved') and Eq(pRow, 'declaring_unit', 'Vcl.StdCtrls') and Eq(pRow, 'declared_in', 'TCustomLabel') and
    Eq(pRow, 'kind', pKind) and (C4Len(pRow, 'candidates') = 0);
end;

function TDLT2c4PasUsesTest.Run(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['--castlib', FFx.P('fx.castlib')];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= FFx.Apply(FFx.P(pUnit), FFx.P(pRules), A);
end;

function TDLT2c4PasUsesTest.J(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['--format', 'json'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= Run(pUnit, pRules, A);
end;

function TDLT2c4PasUsesTest.CRun(const pUnit, pRules: string): TC4Res;
begin
  Result:= FFx.Run(['convert-apply', '--unit', FFx.P('capp\' + pUnit + '.pas'), '--rules', FFx.P(pRules), '--db', FFx.P('capp.sqlite'),
    '--db', FFx.P('clib.sqlite'), '--format', 'json']);
end;

procedure TDLT2c4PasUsesTest.CForm(const pName, pUses: string);
begin
  FFx.Put('capp\' + pName + '.pas', 'unit ' + pName + ';'#10#10'interface'#10#10 + pUses + #10#10'type'#10'  T' + pName + ' = class'#10'    Label1: TLabel;'#10'    procedure Run;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'procedure T' + pName + '.Run;'#10'begin'#10'  Label1.Layout := tlCenter;'#10'  Label1.WordWrap := True;'#10'  Label1.Ghost;'#10'end;'#10#10'end.'#10);
  FFx.Put('capp\' + pName + '.dfm', 'object ' + pName + ': T' + pName + #10'  object Label1: TLabel'#10'  end'#10'end'#10);
end;

procedure TDLT2c4PasUsesTest.SetupFixture;  // dl:ok cognitive-complexity@044d, cyclomatic-complexity@c83d -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2c4pasuses');
  FFx.OutOnly:= True;  // the runner discards stderr (2>$null)
  FFx.Put('LibBase.pas', LIB_BASE);
  FFx.Put('LibOld.pas', LIB_OLD);
  FFx.Put('LibNew.pas', LIB_NEW);
  FFx.Put('F1Form.pas', F1_PAS);
  FFx.Put('F1Form.dfm', 'object F1Form: TF1Form'#10'  object pic1: TPicOld'#10'    Caption = ''p'''#10'  end'#10'end'#10);
  FFx.Put('E0Form.pas', E0_PAS);
  FFx.Put('E0Form.dfm', 'object E0Form: TE0Form'#10'  object pic1: TPicOld'#10'    Caption = ''p'''#10'  end'#10'end'#10);
  FFx.Put('P.dpr', 'program P;'#10#10'uses'#10'  LibBase, LibOld, LibNew, F1Form, E0Form;'#10#10'begin'#10'end.'#10);
  FFx.Put('p.rules', '#convert TPicOld -> TPicNew'#10'#link Caption <- Caption'#10'#link Glyph <- Picture : CastA'#10'#unuse LibOld'#10);
  FFx.Put('p2.rules', '#convert TPicOld -> TPicNew'#10'#link Glyph <- Picture : CastA'#10'#unuse LibOld'#10);
  // p3: link shapes whose .pas sites convert-apply does NOT rewrite (a dotted To / From path)
  FFx.Put('p3.rules', '#convert TPicOld -> TPicNew'#10'#link Glyph.Data <- Caption'#10'#link Caption <- Picture.Data'#10);
  FFx.Put('fx.castlib', 'cast CastA'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign({src});'''#10'end'#10);
  FFx.IndexProject(FFx.P('P.dpr'));
  FRec.Add('V', TFile.Exists(FFx.Db));

  // ============================== dry run
  var R: TC4Res:= J('F1Form.pas', 'p.rules', []);
  FRec.Add('S0', (R.Code = 0) and (R.J <> nil) and (TT2a1.Path(R.J, 'pas_uses') is TJSONArray) and (C4Len(R.J, 'converted') = 1), R.Out);
  var X: TJSONObject:= Row(R.J, 'pic1', 'Caption');
  FRec.Add('M1', Eq(X, 'status', 'mapped') and Eq(X, 'kind', 'property') and Eq(X, 'visibility', 'published') and Eq(X, 'declared_in', 'TPicOld') and  // dl:ok boolean-expression-complexity@7745 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
    Eq(X, 'declaring_unit', 'LibOld') and (Lines(X) = '22') and (C4Int(X, 'count') = 1) and Eq(X, 'from_type', 'TPicOld') and Eq(X, 'to_type', 'TPicNew'), Show(X));
  X:= Row(R.J, 'pic1', 'Picture');
  FRec.Add('M2', Eq(X, 'status', 'cast-refused') and Eq(X, 'kind', 'property') and (Lines(X) = '23'), Show(X));
  var Cna: Integer:= 0;
  for var It: TJSONObject in C4Kinds(R.J, 'cast-not-applied') do
    if C4Int(It, 'line') = 23 then  // dl:ok large-magic-number@237b, magic-literal@237b -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(Cna);
  FRec.Add('M2b', Cna = 1, R.Out);
  X:= Row(R.J, 'pic1', 'Tag2');
  FRec.Add('M3', Eq(X, 'status', 'same-name') and Eq(X, 'kind', 'property') and Eq(X, 'declared_in', 'TPicBase') and Eq(X, 'declaring_unit', 'LibBase') and (Lines(X) = '24'), Show(X));
  X:= Row(R.J, 'pic1', 'Refresh');
  FRec.Add('M4', Eq(X, 'status', 'same-name') and Eq(X, 'kind', 'method') and Eq(X, 'visibility', 'public') and Eq(X, 'declared_in', 'TPicBase') and (Lines(X) = '25'), Show(X));
  X:= Row(R.J, 'pic1', 'DoOld');
  FRec.Add('M5', Eq(X, 'status', 'unmapped') and Eq(X, 'kind', 'method') and Eq(X, 'visibility', 'public') and Eq(X, 'declared_in', 'TPicOld') and  // dl:ok boolean-expression-complexity@1795 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
    Eq(X, 'declaring_unit', 'LibOld') and (Lines(X) = '26,28') and (C4Int(X, 'count') = 2), Show(X));
  X:= Row(R.J, 'pic1', 'OldOnly');
  FRec.Add('M6', Eq(X, 'status', 'unmapped') and Eq(X, 'kind', 'method') and (Lines(X) = '27'), Show(X));
  X:= Row(R.J, 'pic1', 'OnPaint');
  FRec.Add('M7', Eq(X, 'status', 'unmapped') and Eq(X, 'kind', 'event') and (Lines(X) = '30'), Show(X));
  X:= Row(R.J, 'pic1', 'MidOnly');
  FRec.Add('M8', Eq(X, 'status', 'unmapped') and Eq(X, 'declared_in', 'TOldMid') and Eq(X, 'declaring_unit', 'LibOld') and (Lines(X) = '31'), Show(X));
  X:= Row(R.J, '', 'OldGlobal');
  FRec.Add('G1', Eq(X, 'status', 'global-dangling') and Eq(X, 'kind', 'routine') and Eq(X, 'declaring_unit', 'LibOld') and Eq(X, 'from_type', '') and (Lines(X) = '29'), Show(X));
  X:= Row(R.J, '', 'OLD_MAX');
  FRec.Add('G2', Eq(X, 'status', 'global-dangling') and Eq(X, 'kind', 'const') and (Lines(X) = '26'), Show(X));
  var Names: TStringList:= TStringList.Create;
  try
    for var U: TJSONObject in C4Objs(R.J, 'uses') do
      if SameText(C4Str(U, 'action'), 'remove') and SameText(C4Str(U, 'unit'), 'LibOld') then
      begin
        for var Nb: TJSONObject in C4Objs(U, 'needed_by') do
          Names.Add(C4Str(Nb, 'name'));
        Break;
      end;
    FRec.Add('G3', (Names.Count = 2) and (Names.IndexOf('OLD_MAX') >= 0) and (Names.IndexOf('OldGlobal') >= 0), Names.CommaText);
  finally
    Names.Free;
  end;
  FRec.Add('N1', (C4Len(R.J, 'pas_uses') = 11) and (Row(R.J, 'pic1', 'Data') = nil), R.Out);  // dl:ok magic-literal@cbf4 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  // a TYPED class const: since 2.5 (CLASSCONSTVIS25) its Modifiers is 'public typed'; the row says its section's visibility,
  // never 'typed' ('' only on a DB indexed before 2.5)
  X:= Row(R.J, 'pic1', 'TypedK');
  FRec.Add('V2', Eq(X, 'kind', 'const') and SameText(C4Str(X, 'visibility'), 'public'), Show(X));
  var Dry: string:= (if TT2a1.Path(R.J, 'pas_uses') <> nil then TT2a1.Path(R.J, 'pas_uses').ToString else '');
  // ---- discrimination: the same member, no #link -> same-name
  var R2: TC4Res:= J('F1Form.pas', 'p2.rules', []);
  FRec.Add('D1', Eq(Row(R2.J, 'pic1', 'Caption'), 'status', 'same-name'), Show(Row(R2.J, 'pic1', 'Caption')));

  // ---- an ancestor in ANOTHER --db
  FFx.Put('xlib\LibX.pas', 'unit LibX;'#10#10'interface'#10#10'type'#10'  TXRoot = class'#10'  private'#10'    FXTag: Integer;'#10'  public'#10'    property XTag: Integer read FXTag write FXTag;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  FFx.Put('xapp\AppOld.pas', 'unit AppOld;'#10#10'interface'#10#10'uses'#10'  LibX;'#10#10'type'#10'  TAOld = class(TXRoot)'#10'  public'#10'    procedure OldOnly;'#10'  end;'#10#10 +
    '  TANew = class(TXRoot)'#10'  end;'#10#10'implementation'#10#10'procedure TAOld.OldOnly;'#10'begin'#10'end;'#10#10'end.'#10);
  FFx.Put('xapp\AF.pas', 'unit AF;'#10#10'interface'#10#10'uses'#10'  LibX, AppOld;'#10#10'type'#10'  TAF = class(TXRoot)'#10'    a1: TAOld;'#10'    procedure Run;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'procedure TAF.Run;'#10'begin'#10'  a1.XTag := 1;'#10'  a1.OldOnly;'#10'end;'#10#10'end.'#10);
  FFx.Put('xapp\AF.dfm', 'object AF: TAF'#10'  object a1: TAOld'#10'  end'#10'end'#10);
  FFx.Put('xapp\P.dpr', 'program P;'#10#10'uses'#10'  AppOld, AF;'#10#10'begin'#10'end.'#10);
  FFx.Put('x.rules', '#convert TAOld -> TANew'#10);
  FFx.Index(FFx.P('xlib'), FFx.P('xlib.sqlite'));
  FFx.IndexProject(FFx.P('xapp\P.dpr'), FFx.P('xapp.sqlite'));
  var Xr: TC4Res:= FFx.Run(['convert-apply', '--unit', FFx.P('xapp\AF.pas'), '--rules', FFx.P('x.rules'), '--db', FFx.P('xapp.sqlite'), '--db', FFx.P('xlib.sqlite'), '--format', 'json']);
  X:= Row(Xr.J, 'a1', 'XTag');
  FRec.Add('X1', Eq(X, 'status', 'same-name') and Eq(X, 'declared_in', 'TXRoot') and Eq(X, 'declaring_unit', 'LibX') and Eq(X, 'kind', 'property') and (Lines(X) = '20'), Xr.Out);

  // ---- positive control: a converted unit whose code uses nothing
  var E: TC4Res:= J('E0Form.pas', 'p.rules', []);
  FRec.Add('E1', (E.Code = 0) and (C4Len(E.J, 'converted') = 1) and (TT2a1.Path(E.J, 'pas_uses') <> nil) and (C4Len(E.J, 'pas_uses') = 0), E.Out);
  // ---- --no-reconcile-uses: the member rows stay, the global rows go
  var Nr: TC4Res:= J('F1Form.pas', 'p.rules', ['--no-reconcile-uses']);
  var Gd: Integer:= 0;
  for var It: TJSONObject in C4Objs(Nr.J, 'pas_uses') do
    if SameText(C4Str(It, 'status'), 'global-dangling') then
      Inc(Gd);
  FRec.Add('R1', (C4Len(Nr.J, 'pas_uses') = 9) and (Gd = 0), Nr.Out);  // dl:ok magic-literal@096b -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  // ---- text mode
  var T: TC4Res:= Run('F1Form.pas', 'p.rules', []);
  FRec.Add('T1', C4Rx(T.Out, '(?m)^pas uses: 5 unmapped, 2 global-dangling, 2 same-name, 1 mapped, 1 cast-refused, 0 not-rewritten\s*$'), T.Out);
  FRec.Add('T2', C4Rx(T.Out, '(?m)^  unmapped pic1\.DoOld \(method, public, TPicOld in LibOld\) -- lines 26, 28\s*$') and
    C4Rx(T.Out, '(?m)^  unmapped pic1\.MidOnly \(method, public, TOldMid in LibOld\) -- line 31\s*$'), T.Out);
  var T0: TC4Res:= Run('E0Form.pas', 'p.rules', []);
  FRec.Add('T3', (T0.Code = 0) and not C4Rx(T0.Out, 'pas uses:'), T0.Out);
  // ---- not-rewritten
  var R3: TC4Res:= J('F1Form.pas', 'p3.rules', []);
  X:= Row(R3.J, 'pic1', 'Caption');
  FRec.Add('W1', Eq(X, 'status', 'not-rewritten') and Eq(X, 'kind', 'property') and (Lines(X) = '22'), Show(X));
  X:= Row(R3.J, 'pic1', 'Picture');
  FRec.Add('W2', Eq(X, 'status', 'not-rewritten') and (Lines(X) = '23'), Show(X));
  FRec.Add('W3', Length(C4Kinds(R3.J, 'access-site-rewritten')) = 0, R3.Out);
  var T3: TC4Res:= Run('F1Form.pas', 'p3.rules', []);
  FRec.Add('W4', C4Rx(T3.Out, '(?m)^pas uses: .*, 2 not-rewritten\s*$') and
    C4Rx(T3.Out, '(?m)^  not-rewritten pic1\.Caption \(property, published, TPicOld in LibOld\) -- line 22\s*$'), T3.Out);
  // ---- --apply reports the same rows
  var A: TC4Res:= J('F1Form.pas', 'p.rules', ['--apply', '--no-backup', '--no-reindex']);
  FRec.Add('A1', (A.Code = 0) and (C4Len(A.J, 'pas_uses') = 11) and (TT2a1.Path(A.J, 'pas_uses').ToString = Dry), 'apply: ' + A.Out);  // dl:ok magic-literal@c63a -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant

  // ---- SAME-NAMED CLASSES: the From class comes through the UNIT'S SCOPE
  FFx.Put('clib\FMX.StdCtrls.pas', 'unit FMX.StdCtrls;'#10#10'interface'#10#10'type'#10'  TLabel = class'#10'  private'#10'    FWordWrap: Boolean;'#10'  public'#10'    property WordWrap: Boolean read FWordWrap write FWordWrap;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  FFx.Put('clib\Vcl.StdCtrls.pas', 'unit Vcl.StdCtrls;'#10#10'interface'#10#10'type'#10'  TTextLayout = (tlTop, tlCenter, tlBottom);'#10#10'  TCustomLabel = class'#10'  private'#10'    FLayout: TTextLayout;'#10 +
    '    FWordWrap: Boolean;'#10'  public'#10'    property Layout: TTextLayout read FLayout write FLayout;'#10'    property WordWrap: Boolean read FWordWrap write FWordWrap;'#10'  end;'#10#10 +
    '  TLabel = class(TCustomLabel)'#10'  end;'#10#10'  TStaticText = class'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  CForm('CVcl', 'uses'#10'  Vcl.StdCtrls;');
  CForm('COrder', 'uses'#10'  Vcl.StdCtrls, FMX.StdCtrls,'#10'  Vcl.StdCtrls;');
  CForm('CFmx', 'uses'#10'  FMX.StdCtrls;');
  CForm('CNone', 'uses'#10'  CVcl;');
  FFx.Put('capp\P.dpr', 'program P;'#10#10'uses'#10'  CVcl, COrder, CFmx, CNone;'#10#10'begin'#10'end.'#10);
  FFx.Put('c.rules', '#convert TLabel -> TStaticText'#10);
  FFx.Put('cq.rules', '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText'#10);
  FFx.Index(FFx.P('clib'), FFx.P('clib.sqlite'));
  FFx.IndexProject(FFx.P('capp\P.dpr'), FFx.P('capp.sqlite'));
  var C0: TC4Res:= FFx.Run(['sql', '--db', FFx.P('clib.sqlite'), '--query', 'select qualified_name from symbols where name = ''TLabel'' and kind = ''class'' order by id']);
  FRec.Add('C0', C4Rx(C0.Out, '(?s)FMX\.StdCtrls\.TLabel.*Vcl\.StdCtrls\.TLabel'), C0.Out);
  var C: TC4Res:= CRun('CVcl', 'c.rules');
  FRec.Add('C1', IsVcl(Row(C.J, 'Label1', 'WordWrap'), 'property'), Show(Row(C.J, 'Label1', 'WordWrap')));
  FRec.Add('C2', IsVcl(Row(C.J, 'Label1', 'Layout'), 'property'), Show(Row(C.J, 'Label1', 'Layout')));
  X:= Row(C.J, 'Label1', 'Ghost');
  FRec.Add('C3', Eq(X, 'resolution', 'member-not-found') and Eq(X, 'kind', '') and Eq(X, 'declaring_unit', '') and Eq(X, 'status', 'unmapped'), Show(X));
  var Cv: TC4Res:= C;
  C:= CRun('COrder', 'c.rules');
  FRec.Add('C4', IsVcl(Row(C.J, 'Label1', 'Layout'), 'property'), Show(Row(C.J, 'Label1', 'Layout')));
  C:= CRun('CFmx', 'c.rules');
  X:= Row(C.J, 'Label1', 'WordWrap');
  FRec.Add('C5', Eq(X, 'resolution', 'resolved') and Eq(X, 'declaring_unit', 'FMX.StdCtrls') and Eq(X, 'declared_in', 'TLabel'), Show(X));
  X:= Row(C.J, 'Label1', 'Layout');
  FRec.Add('C6', Eq(X, 'resolution', 'member-not-found') and Eq(X, 'declaring_unit', ''), Show(X));
  // OWNER RULING 2026-10-11: a bare #convert From the unit's scope cannot settle is INFERRED from hard evidence or REFUSED.
  C:= CRun('CNone', 'c.rules');
  FRec.Add('C7', (C.J <> nil) and (TT2a1.PathStr(C.J, 'refused') = 'false') and IsVcl(Row(C.J, 'Label1', 'WordWrap'), 'property') and
    (TT2a1.PathStr(C.J, 'qualify_fixes[0].outcome') = 'inferred') and (TT2a1.PathStr(C.J, 'qualify_fixes[0].chosen') = 'Vcl.StdCtrls.TLabel'), C.Out);
  var Tx: TC4Res:= FFx.Run(['convert-apply', '--unit', FFx.P('capp\CNone.pas'), '--rules', FFx.P('c.rules'), '--db', FFx.P('capp.sqlite'), '--db', FFx.P('clib.sqlite')]);
  FRec.Add('C8', C4Rx(Tx.Out, '#convert TLabel resolved to Vcl\.StdCtrls\.TLabel \(line 1\): inferred from the form file CNone\.dfm \(VCL\); qualify the line to silence this: #convert Vcl\.StdCtrls\.TLabel -> TStaticText'), Tx.Out);
  C:= CRun('CNone', 'cq.rules');
  FRec.Add('C9', IsVcl(Row(C.J, 'Label1', 'Layout'), 'property'), Show(Row(C.J, 'Label1', 'Layout')));
  var NoRes: Integer:= 0;
  for var It: TJSONObject in C4Objs(Cv.J, 'pas_uses') do
    if (C4Str(It, 'instance') <> '') and (C4Str(It, 'resolution') = '') then
      Inc(NoRes);
  FRec.Add('C10', (NoRes = 0) and Eq(Row(Xr.J, 'a1', 'XTag'), 'resolution', 'resolved'), Cv.Out);
  // ---- capability
  var Ic: TC4Res:= FFx.Run(['info', '--json']);
  FRec.Add('K', (Ic.J <> nil) and C4IsTrue(Ic.J, 'capabilities.pas_uses'));
  FRec.Add('K2', (Ic.J <> nil) and C4IsTrue(Ic.J, 'capabilities.pas_uses_resolution'));
end;

procedure TDLT2c4PasUsesTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT2c4PasUsesTest.PasUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('PasUsesCheck', ['V', 'S0', 'M1', 'M2', 'M2b', 'M3', 'M4', 'M5', 'M6', 'M7', 'M8', 'G1', 'G2', 'G3', 'N1', 'V2', 'D1', 'X1', 'E1', 'R1',
    'T1', 'T2', 'T3', 'W1', 'W2', 'W3', 'W4', 'A1', 'C0', 'C1', 'C2', 'C3', 'C4', 'C5', 'C6', 'C7', 'C8', 'C9', 'C10', 'K', 'K2']);
  TDUnitX.RegisterTestFixture(TDLT2c4PasUsesTest);

end.