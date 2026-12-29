unit DLT.V260fpfix262.FlowExprFp;

/// <summary>2.6 FPFIX26-2: the false-positive shapes of fourteen flow and expression rules that FPJUDGE26-1 found on real
/// projects, each with positive controls that must keep firing: contradictory-condition (tiny bound), managed-type-raw-memory
/// (own routine named Move), network-client-without-timeout (inline var), container-items-leak (a loop over Values),
/// global-formatsettings-modified (const argument), ignored-must-use-result (Locate that only puts the cursor back),
/// empty-procedure-body (test double, conditional body), case-magic-numbers (month, number to enum value),
/// float-equality-comparison (equality helper), writeln-in-source (text file), inherited-bare (message / event handler,
/// parameterless constructor), sleep-in-vcl (Sleep(0)), double-free (undeclared callee), pchar-arithmetic (pointer difference).</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the rules named. Line numbers are found in the
/// fixture text by marker, so a moved line cannot hide a finding. Category v260fpfix262.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The flow and expression narrowings with positive controls.</summary>
  [TestFixture]
  [Category('v260fpfix262')]
  TDLTV260fpfix262FlowExprFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260fpfix262Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON;

const
  UNIT_SRC: array[0..335] of string = (
    'unit Fp2;',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils, System.Classes, System.Generics.Collections, System.Net.HttpClient, FireDAC.Comp.Client;',
    '',
    'type',
    '  TLevel = (lvLow, lvMid, lvHigh);',
    '  TRec = record',
    '    Name: string;',
    '  end;',
    '  TPt = record',
    '    X, Y: Double;',
    '  end;',
    '  TItem = class',
    '  public',
    '    procedure Touch;',
    '  end;',
    '  ILog = interface',
    '    [''{5B0C2C57-7A5C-4F0E-9B7E-0C6A1B2C3D4E}'']',
    '    procedure Log(const S: string);',
    '  end;',
    '  TRealLog = class(TInterfacedObject, ILog)',
    '    procedure Log(const S: string);',
    '  end;',
    '  TOther = class',
    '  public',
    '    procedure Move(const S: string);',
    '    procedure Go(const R: TRec);',
    '    procedure Take(var C: Char);',
    '  end;',
    '',
    'function ScanStr(const S: string; var Pos: Integer; const Symbol: string): Boolean;',
    'procedure TakeVar(var C: Char);',
    '',
    'implementation',
    '',
    'procedure TItem.Touch;',
    'begin',
    '  Writeln(''t'');',
    'end;',
    '',
    'procedure TRealLog.Log(const S: string);  // EP4',
    'begin',
    'end;',
    '',
    'procedure TOther.Move(const S: string);',
    'begin',
    '  Writeln(S);',
    'end;',
    '',
    'procedure TOther.Go(const R: TRec);',
    'var',
    '  L: TRec;',
    'begin',
    '  L := R;',
    '  Move(L);                         // MM4',
    'end;',
    '',
    'procedure TOther.Take(var C: Char);',
    'begin',
    '  C := '','';',
    'end;',
    '',
    'function ScanStr(const S: string; var Pos: Integer; const Symbol: string): Boolean;',
    'begin',
    '  Inc(Pos);',
    '  Result := S = Symbol;',
    'end;',
    '',
    'procedure TakeVar(var C: Char);',
    'begin',
    '  C := ''.'';',
    'end;',
    '',
    'procedure OnlyTraced;  // EP3',
    'begin',
    '  {$IFDEF FP2_TRACE_OFF}Writeln(''traced'');{$ENDIF}',
    'end;',
    '',
    'procedure Conditions(V: Double);',
    'begin',
    '  if (V > 0) and (V <= 1E-300) then Writeln(''tiny'');        // CC1',
    '  if (V > 5) and (V < 3) then Writeln(''never'');             // CC2',
    '  if (V > 1E-300) and (V < 1E-300) then Writeln(''never'');   // CC3',
    'end;',
    '',
    'procedure Moves(const A, B: TRec);',
    'var',
    '  R1, R2: TRec;',
    '',
    '  procedure PlanOne(const U: TRec);',
    '',
    '    procedure Move(const X: TRec);',
    '    begin',
    '      Writeln(X.Name);',
    '    end;',
    '',
    '  begin',
    '    R1 := U;',
    '    Move(R1);                      // MM1',
    '  end;',
    '',
    'begin',
    '  PlanOne(A);',
    '  R2 := B;',
    '  Move(R1, R2, SizeOf(R1));        // MM2',
    'end;',
    '',
    'procedure Nets;',
    'begin',
    '  var C1 := TIdHTTP.Create(nil);   // NT1',
    '  try',
    '    C1.ReadTimeout := 5000;',
    '    C1.Get(''http://localhost'');',
    '  finally',
    '    C1.Free;',
    '  end;',
    '  var C2 := TIdHTTP.Create(nil);   // NT2',
    '  try',
    '    C2.Get(''http://localhost'');',
    '  finally',
    '    C2.Free;',
    '  end;',
    'end;',
    '',
    'procedure ItemsFreed;',
    'var',
    '  D: TDictionary<Integer, TItem>;',
    '  L: TItem;',
    'begin',
    '  D := TDictionary<Integer, TItem>.Create;',
    '  D.Add(1, TItem.Create);          // CI1',
    '  for L in D.Values do L.Free;',
    '  D.Free;',
    'end;',
    '',
    'procedure ItemsFreedInline;',
    'var',
    '  D: TDictionary<Integer, TItem>;',
    'begin',
    '  D := TDictionary<Integer, TItem>.Create;',
    '  D.Add(1, TItem.Create);          // CI3',
    '  for var L in D.Values.ToArray do L.Free;',
    '  D.Free;',
    'end;',
    '',
    'procedure ItemsTouched;',
    'var',
    '  D: TDictionary<Integer, TItem>;',
    '  L: TItem;',
    'begin',
    '  D := TDictionary<Integer, TItem>.Create;',
    '  D.Add(1, TItem.Create);          // CI2',
    '  for L in D.Values do L.Touch;',
    '  D.Free;',
    'end;',
    '',
    'procedure ItemsKeysOnly;',
    'var',
    '  D: TDictionary<Integer, TItem>;',
    '  K: Integer;',
    'begin',
    '  D := TDictionary<Integer, TItem>.Create;',
    '  D.Add(1, TItem.Create);          // CI4',
    '  for K in D.Keys do Writeln(K);',
    '  D.Free;',
    'end;',
    '',
    'procedure Formats(const S: string; Box: TOther);',
    'var',
    '  P: Integer;',
    'begin',
    '  P := 1;',
    '  if ScanStr(S, P, FormatSettings.TimeAMString) then Writeln(''am'');  // FS1',
    '  TakeVar(FormatSettings.DecimalSeparator);                          // FS2',
    '  Box.Take(FormatSettings.DecimalSeparator);                         // FS3',
    '  NobodyKnows(P, FormatSettings.TimePMString);                       // FS4',
    '  FormatSettings.DecimalSeparator := ''.'';                            // FS5',
    'end;',
    '',
    'procedure Reselect(Q: TFDMemTable; Id: Integer; Again: Boolean);',
    'begin',
    '  Q.DisableControls;',
    '  try',
    '    if Id > 0 then Q.Locate(''ID'', Id, [])                // IU1',
    '    else if Again then Q.Append;',
    '  finally',
    '    Q.EnableControls;',
    '  end;',
    'end;',
    '',
    'procedure LocateEdit(Q: TFDMemTable; Id: Integer);',
    'begin',
    '  Q.Locate(''ID'', Id, []);                                // IU2',
    '  Q.Edit;',
    'end;',
    '',
    'procedure LocateRead(Q: TFDMemTable; Id: Integer; var S: string);',
    'begin',
    '  if Id > 0 then Q.Locate(''ID'', Id, []);                 // IU3',
    '  S := Q.FieldByName(''NAME'').AsString;',
    'end;',
    '',
    'procedure LocateLoop(Q: TFDMemTable; var S: string);',
    'var',
    '  I: Integer;',
    'begin',
    '  for I := 1 to 3 do',
    '  begin',
    '    S := S + Q.FieldByName(''NAME'').AsString;',
    '    Q.Locate(''ID'', I, []);                               // IU4',
    '  end;',
    'end;',
    '',
    'procedure LocateField(tblFtrs: TFDMemTable; Id: Integer; var S: string);',
    'begin',
    '  tblFtrs.Locate(''ID'', Id, []);                          // IU5',
    '  S := tblFtrsNAME.DisplayText;',
    'end;',
    '',
    'procedure LocateHolder(Q: TFDMemTable; Id: Integer; var S: string);',
    'begin',
    '  Q.Locate(''ID'', Id, []);                                // IU6',
    '  S := FPageF.DrFileName.AsString;',
    'end;',
    '',
    'procedure DoClose;',
    'begin',
    '  Writeln(''close'');',
    'end;',
    '',
    'function DaysOf(Month, Status: Integer): Integer;',
    'begin',
    '  Result := 28;',
    '  case Month of',
    '    4, 6, 9, 11: Result := 30;     // CM1',
    '  end;',
    '  case Status of',
    '    3: DoClose;                    // CM2',
    '    7: Writeln(''open'');',
    '  end;',
    '  case Month of',
    '    13: Result := 0;               // CM5',
    '  end;',
    'end;',
    '',
    'function LevelOf(N: Integer): TLevel;',
    'begin',
    '  case N of',
    '    1: Result := lvLow;',
    '    2: Result := lvMid;',
    '    3: Result := lvHigh;           // CM3',
    '  else Result := lvLow;',
    '  end;',
    'end;',
    '',
    'procedure Paint(N: Integer; var Color: Integer);',
    'begin',
    '  case N of',
    '    3: Color := clRed;             // CM4',
    '    4: Color := clLime;',
    '  end;',
    'end;',
    '',
    'function LevelMixed(N: Integer): TLevel;',
    'begin',
    '  Result := lvLow;',
    '  case N of',
    '    3: Result := lvMid;            // CM6',
    '    4: DoClose;',
    '  end;',
    'end;',
    '',
    'function Fp_Eq(X: Double; Y: Double): Boolean;',
    'begin',
    '  Fp_Eq := X = Y;                  // FE1',
    'end;',
    '',
    'function C_Equal(const Z1: TPt; const Z2: TPt): Boolean;',
    'begin',
    '  C_Equal := (Z1.X = Z2.X) and (Z1.Y = Z2.Y);  // FE2',
    'end;',
    '',
    'procedure Pay(Price, Total: Double);',
    'begin',
    '  if Price = Total then DoClose;   // FE3',
    'end;',
    '',
    'function AtLimit(V, Lsl, Usl: Double): Boolean;',
    'begin',
    '  AtLimit := (V = Lsl) or (V = Usl);  // FE4',
    'end;',
    '',
    'procedure Writes(const S: string);',
    'var',
    '  F: TextFile;',
    'begin',
    '  AssignFile(F, ''x.log'');',
    '  Rewrite(F);',
    '  WriteLn(F, ''x'');                 // WL1',
    '  WriteLn(F);                      // WL5',
    '  WriteLn(''got here'');             // WL2',
    '  WriteLn(ErrOutput, ''x'');         // WL3',
    '  WriteLn(S);                      // WL4',
    '  CloseFile(F);',
    'end;',
    '',
    'procedure Frees;',
    'var',
    '  A1, B1, C1: TItem;',
    'begin',
    '  A1 := TItem.Create;',
    '  A1.Free;',
    '  LoadUnknown(1, A1);',
    '  A1.Free;                         // DF1',
    '  B1 := TItem.Create;',
    '  B1.Free;',
    '  LogUnknown(1);',
    '  B1.Free;                         // DF2',
    '  C1 := TItem.Create;',
    '  C1.Free;',
    '  LogUnknown(C1.ClassName);',
    '  C1.Free;                         // DF3',
    'end;',
    '',
    'procedure Chars(P, P1: PAnsiChar; N: Integer; var L: Integer);',
    'begin',
    '  L := P - P1;                     // PC1',
    '  P := P + 4;                      // PC2',
    '  P := P - N;                      // PC3',
    '  L := P - PAnsiChar(P1);          // PC4',
    'end;',
    '',
    'end.');

  FORM_SRC: array[0..60] of string = (
    'unit Fp2Form;',
    '',
    'interface',
    '',
    'uses',
    '  Winapi.Messages, Vcl.Forms, Vcl.Controls;',
    '',
    'type',
    '  TBaseForm = class(TForm)',
    '  end;',
    '  TFp2Form = class(TBaseForm)',
    '    procedure Button1Click(Sender: TObject);',
    '    procedure ComboChange(Sender: TObject);',
    '  private',
    '    procedure WmUser(var Msg: TMessage); message WM_USER;',
    '    procedure Helper(A: Integer);',
    '  public',
    '    constructor Create(AOwner: TComponent; X: Integer);',
    '  end;',
    '  TSvc = class(TObject)',
    '  public',
    '    constructor Create;',
    '  end;',
    '',
    'implementation',
    '',
    '{$R *.dfm}',
    '',
    'procedure TFp2Form.Button1Click(Sender: TObject);  // EP2',
    'begin',
    'end;',
    '',
    'procedure TFp2Form.ComboChange(Sender: TObject);',
    'begin',
    '  inherited;                       // IB2',
    '  Sleep(0);                        // SL1',
    '  Sleep(2000);                     // SL2',
    'end;',
    '',
    'procedure TFp2Form.WmUser(var Msg: TMessage);',
    'begin',
    '  inherited;                       // IB1',
    'end;',
    '',
    'procedure TFp2Form.Helper(A: Integer);',
    'begin',
    '  inherited;                       // IB5',
    '  Sleep(A);                        // SL3',
    'end;',
    '',
    'constructor TFp2Form.Create(AOwner: TComponent; X: Integer);',
    'begin',
    '  inherited;                       // IB4',
    'end;',
    '',
    'constructor TSvc.Create;',
    'begin',
    '  inherited;                       // IB3',
    'end;',
    '',
    'end.');

  FAKE_SRC: array[0..25] of string = (
    'unit Fp2Fake;',
    '',
    'interface',
    '',
    'uses',
    '  Fp2;',
    '',
    'type',
    '  TFakeLog = class(TInterfacedObject, ILog)',
    '    procedure Log(const S: string);',
    '  end;',
    '  TPlainHelper = class',
    '    procedure Forgotten;',
    '  end;',
    '',
    'implementation',
    '',
    'procedure TFakeLog.Log(const S: string);  // EP1',
    'begin',
    'end;',
    '',
    'procedure TPlainHelper.Forgotten;  // EP5',
    'begin',
    'end;',
    '',
    'end.');

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].EndsWith(pNeedle) then
      Exit(I + 1);
end;

{ --json: 2.11 prints equal findings of a file in one line of the text }
function Fires(const pOut, pFile, pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  var From: Integer:= pOut.IndexOf('[');
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(From, pOut.LastIndexOf(']') - From + 1));
  try
    if Json is TJSONArray then
      for var E: TJSONValue in TJSONArray(Json) do
        if (E.GetValue<string>('rule', '') = pRule) and (E.GetValue<Integer>('start_line', 0) = pLine)
          and E.GetValue<string>('file_path', '').EndsWith(pFile, True) then Exit(True);
  finally
    Json.Free;
  end;
end;

procedure TDLTV260fpfix262FlowExprFpTest.SetupFixture;
const
  CRules =
    'contradictory-condition,managed-type-raw-memory,network-client-without-timeout,container-items-leak,' +
    'global-formatsettings-modified,ignored-must-use-result,empty-procedure-body,case-magic-numbers,float-equality-comparison,' +
    'writeln-in-source,inherited-bare,sleep-in-vcl,double-free,pchar-arithmetic';
  COutHead = 700; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260fpfix262');
  try
    Fx.Put('src\Fp2.pas', string.Join(#10, UNIT_SRC));
    Fx.Put('src\Fp2Form.pas', string.Join(#10, FORM_SRC));
    Fx.Put('src\Tests\Fp2Fake.pas', string.Join(#10, FAKE_SRC));
    var Db: string:= Fx.P('flow.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    Fx.OutOnly:= True;
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--rule', CRules]);
    { id, rule, file (U unit / V form unit / T test double), marker, fires (1) or silent (0), what }
    var Cases: TArray<TArray<string>>:= [
      ['cc1', 'contradictory-condition', 'U', 'CC1', '0', 'a bound of 1E-300 is not zero'],
      ['cc2', 'contradictory-condition', 'U', 'CC2', '1', 'V > 5 and V < 3 (control)'],
      ['cc3', 'contradictory-condition', 'U', 'CC3', '1', 'the same tiny bound, both strict (control)'],
      ['mm1', 'managed-type-raw-memory', 'U', 'MM1', '0', 'a nested routine named Move'],
      ['mm4', 'managed-type-raw-memory', 'U', 'MM4', '0', 'a method named Move of the calling class'],
      ['mm2', 'managed-type-raw-memory', 'U', 'MM2', '1', 'System.Move on a record with a string, another class has a Move (control)'],
      ['nt1', 'network-client-without-timeout', 'U', 'NT1', '0', 'inline var, timeout set below'],
      ['nt2', 'network-client-without-timeout', 'U', 'NT2', '1', 'inline var, only the other client has a timeout (control)'],
      ['ci1', 'container-items-leak', 'U', 'CI1', '0', 'for L in D.Values do L.Free'],
      ['ci3', 'container-items-leak', 'U', 'CI3', '0', 'for var L in D.Values.ToArray do L.Free'],
      ['ci2', 'container-items-leak', 'U', 'CI2', '1', 'a Values loop that frees nothing (control)'],
      ['ci4', 'container-items-leak', 'U', 'CI4', '1', 'a Keys loop (control)'],
      ['fs1', 'global-formatsettings-modified', 'U', 'FS1', '0', 'const argument beside a var one'],
      ['fs4', 'global-formatsettings-modified', 'U', 'FS4', '0', 'a callee nobody declares'],
      ['fs2', 'global-formatsettings-modified', 'U', 'FS2', '1', 'var argument of a routine (control)'],
      ['fs3', 'global-formatsettings-modified', 'U', 'FS3', '1', 'var argument of a method (control)'],
      ['fs5', 'global-formatsettings-modified', 'U', 'FS5', '1', 'assignment (control)'],
      ['iu1', 'ignored-must-use-result', 'U', 'IU1', '0', 'Locate puts the cursor back, Append only in the other branch'],
      ['iu2', 'ignored-must-use-result', 'U', 'IU2', '1', 'Locate then Edit (control)'],
      ['iu3', 'ignored-must-use-result', 'U', 'IU3', '1', 'Locate then FieldByName (control)'],
      ['iu4', 'ignored-must-use-result', 'U', 'IU4', '1', 'Locate, record read at the top of the loop (control)'],
      ['iu5', 'ignored-must-use-result', 'U', 'IU5', '1', 'Locate then a persistent field of the dataset (control)'],
      ['iu6', 'ignored-must-use-result', 'U', 'IU6', '1', 'Locate then a field value through a holder (control)'],
      ['ep1', 'empty-procedure-body', 'T', 'EP1', '0', 'interface method of a test double'],
      ['ep3', 'empty-procedure-body', 'U', 'EP3', '0', 'body holds a conditional statement'],
      ['ep2', 'empty-procedure-body', 'V', 'EP2', '1', 'empty event handler (control)'],
      ['ep4', 'empty-procedure-body', 'U', 'EP4', '0', '2.8: a method the interface demands is empty by contract, in production code as well'],
      ['ep5', 'empty-procedure-body', 'T', 'EP5', '1', 'method of a test class without an interface (control)'],
      ['cm1', 'case-magic-numbers', 'U', 'CM1', '0', 'month numbers'],
      ['cm3', 'case-magic-numbers', 'U', 'CM3', '0', 'number to enum value, one to one'],
      ['cm2', 'case-magic-numbers', 'U', 'CM2', '1', 'case Status of 3: DoClose (control)'],
      ['cm4', 'case-magic-numbers', 'U', 'CM4', '1', 'number to a colour of the library (control)'],
      ['cm5', 'case-magic-numbers', 'U', 'CM5', '1', 'month 13 (control)'],
      ['cm6', 'case-magic-numbers', 'U', 'CM6', '1', 'one arm acts instead of naming (control)'],
      ['fe1', 'float-equality-comparison', 'U', 'FE1', '0', 'own name as result: Fp_Eq := X = Y'],
      ['fe2', 'float-equality-comparison', 'U', 'FE2', '0', 'C_Equal over record members'],
      ['fe3', 'float-equality-comparison', 'U', 'FE3', '1', 'if Price = Total (control)'],
      ['fe4', 'float-equality-comparison', 'U', 'FE4', '1', 'a limit test, not an equality helper (control)'],
      ['wl1', 'writeln-in-source', 'U', 'WL1', '0', 'WriteLn to a text file'],
      ['wl5', 'writeln-in-source', 'U', 'WL5', '0', 'empty line to a text file'],
      ['wl2', 'writeln-in-source', 'U', 'WL2', '1', 'WriteLn of a literal (control)'],
      ['wl3', 'writeln-in-source', 'U', 'WL3', '1', 'WriteLn to ErrOutput (control)'],
      ['wl4', 'writeln-in-source', 'U', 'WL4', '1', 'WriteLn of a string variable (control)'],
      ['ib1', 'inherited-bare', 'V', 'IB1', '0', 'message handler'],
      ['ib2', 'inherited-bare', 'V', 'IB2', '0', 'event handler of a form'],
      ['ib3', 'inherited-bare', 'V', 'IB3', '0', 'parameterless constructor'],
      ['ib4', 'inherited-bare', 'V', 'IB4', '1', 'hiding constructor with parameters (control)'],
      ['ib5', 'inherited-bare', 'V', 'IB5', '1', 'private method with parameters (control)'],
      ['sl1', 'sleep-in-vcl', 'V', 'SL1', '0', 'Sleep(0)'],
      ['sl2', 'sleep-in-vcl', 'V', 'SL2', '1', 'Sleep(2000) (control)'],
      ['sl3', 'sleep-in-vcl', 'V', 'SL3', '1', 'Sleep of a variable (control)'],
      ['df1', 'double-free', 'U', 'DF1', '0', 'passed whole to a routine nobody declares'],
      ['df2', 'double-free', 'U', 'DF2', '1', 'a call without the object between (control)'],
      ['df3', 'double-free', 'U', 'DF3', '1', 'a member of the object passed (control)'],
      ['pc1', 'pchar-arithmetic', 'U', 'PC1', '0', 'pointer minus pointer'],
      ['pc4', 'pchar-arithmetic', 'U', 'PC4', '0', 'pointer minus a pointer cast'],
      ['pc2', 'pchar-arithmetic', 'U', 'PC2', '1', 'P + 4 (control)'],
      ['pc3', 'pchar-arithmetic', 'U', 'PC3', '1', 'P - N (control)']];
    for var C: TArray<string> in Cases do
    begin
      var FileNm: string:= if C[2] = 'U' then 'Fp2.pas' else if C[2] = 'V' then 'Fp2Form.pas' else 'Fp2Fake.pas';
      var Rel: string:= if C[2] = 'T' then 'src\Tests\' + FileNm else 'src\' + FileNm;
      var Ln: Integer:= LineOf(Fx.Text(Rel).Replace(#13, '').Split([#10]), '// ' + C[3]);
      var Hit: Boolean:= Fires(Lint.Out, FileNm, C[1], Ln);
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[4] = '1')), C[5] + ': ' + C[1] + ' fired=' + BoolToStr(Hit, True) + ' (line ' +
        IntToStr(Ln) + ', wanted ' + C[4] + ') out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260fpfix262FlowExprFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260fpfix262FlowExprFpTest.V260fpfix262Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260fpfix262Check', [
    'index', 'cc1', 'cc2', 'cc3', 'mm1', 'mm4', 'mm2', 'nt1', 'nt2', 'ci1', 'ci3', 'ci2', 'ci4', 'fs1', 'fs4', 'fs2', 'fs3', 'fs5',
    'iu1', 'iu2', 'iu3', 'iu4', 'iu5', 'iu6', 'ep1', 'ep3', 'ep2', 'ep4', 'ep5', 'cm1', 'cm3', 'cm2', 'cm4', 'cm5', 'cm6', 'fe1',
    'fe2', 'fe3', 'fe4', 'wl1', 'wl5', 'wl2', 'wl3', 'wl4', 'ib1', 'ib2', 'ib3', 'ib4', 'ib5', 'sl1', 'sl2', 'sl3', 'df1', 'df2',
    'df3', 'pc1', 'pc4', 'pc2', 'pc3']);
  TDUnitX.RegisterTestFixture(TDLTV260fpfix262FlowExprFpTest);

end.
