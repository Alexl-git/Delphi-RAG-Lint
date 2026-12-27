unit DLT.V300r7.Variants;

/// <summary>2.10: rules that reported nothing in 160 code bases, given a common variant of their own case.</summary>
/// <remarks>Each case is a rule, a source and the lines the rule must report; '-' stands for none. The rules of the default set
/// and the OFF rules run alike: the case names its rule. Category v300r7.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test.</summary>
  [TestFixture]
  [Category('v300r7')]
  TDLTV300R7Test = class
  strict private
    FWork: string;
    procedure Check(const pRule, pSource, pLines: string);
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The rule reports exactly these lines.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pText">The routine, ~ for a line break; line 1 of it is line 5 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('ElementOfLocalArray', 'address-of-local-returned|function F: PChar;~var B: array[0..31] of Char;~begin~  B[0] := #0;~  Result := @B[0];~end;|9', '|')]
    [TestCase('ElementOfDynamicArray', 'address-of-local-returned|function F: PInteger;~var B: TArray<Integer>;~begin~  SetLength(B, 2);~  Result := @B[0];~end;|-', '|')]
    [TestCase('ElementOfParameterArray', 'address-of-local-returned|function F(const B: array of Integer): PInteger;~begin~  Result := @B[0];~end;|-', '|')]
    [TestCase('ElementOfTypedConstant', 'address-of-local-returned|function F: PInteger;~const B: array[0..1] of Integer = (1, 2);~begin~  Result := @B[0];~end;|-', '|')]
    [TestCase('SameValueMinDouble', 'epsilon-too-small|function F(A, B: Double): Boolean;~begin~  Result := SameValue(A, B, MinDouble);~end;|7', '|')]
    [TestCase('SameValueUsable', 'epsilon-too-small|function F(A, B: Double): Boolean;~begin~  Result := SameValue(A, B, 1E-9) or SameValue(A, B);~end;|-', '|')]
    [TestCase('ConditionField', 'monitor-wait-not-in-loop|type~  TQ = class~    FCond: TConditionVariableCS;~    FLock: TCriticalSection;~    FEvent: TEvent;~    procedure Take;~  end;~procedure TQ.Take;~begin~  FCond.WaitFor(FLock, 1);~  Self.FCond.WaitFor(FLock, 1);~end;|14 15', '|')]
    [TestCase('ConditionFieldInLoop', 'monitor-wait-not-in-loop|type~  TQ = class~    FCond: TConditionVariableCS;~    FLock: TCriticalSection;~    FEvent: TEvent;~    procedure Take;~  end;~procedure TQ.Take;~begin~  while FLock <> nil do FCond.WaitFor(FLock, 1);~end;|-', '|')]
    [TestCase('EventField', 'monitor-wait-not-in-loop|type~  TQ = class~    FCond: TConditionVariableCS;~    FLock: TCriticalSection;~    FEvent: TEvent;~    procedure Take;~  end;~procedure TQ.Take;~begin~  FEvent.WaitFor(1);~end;|-', '|')]
    [TestCase('LocalHidesConditionField', 'monitor-wait-not-in-loop|type~  TQ = class~    FCond: TConditionVariableCS;~    FLock: TCriticalSection;~    FEvent: TEvent;~    procedure Take;~  end;~procedure TQ.Take;~var FCond: TEvent;~begin~  FCond.WaitFor(1);~end;|-', '|')]
    [TestCase('SeedWithUnit', 'fixed-random-seed|procedure P;~begin~  System.RandSeed := 42;~end;|7', '|')]
    [TestCase('SeedOfOtherObject', 'fixed-random-seed|procedure P(Game: TGame);~begin~  Game.RandSeed := 42;~end;|-', '|')]
    [TestCase('TextAroundMessage', 'exception-text-in-response|procedure P(Response: TWebResponse);~begin~  try~    Beep;~  except~    on E: Exception do~      Response.Content := ''Error: '' + E.Message;~  end;~end;|11', '|')]
    [TestCase('MessageInFormat', 'exception-text-in-response|procedure P(Response: TWebResponse);~begin~  try~    Beep;~  except~    on E: Exception do~      Response.Content := Format(''<p>%s</p>'', [E.Message]);~  end;~end;|11', '|')]
    [TestCase('MessageSent', 'exception-text-in-response|procedure P(Response: TWebResponse);~begin~  try~    Beep;~  except~    on E: Exception do~      Response.Send(''Error: '' + E.Message);~  end;~end;|11', '|')]
    [TestCase('TextWithoutMessage', 'exception-text-in-response|procedure P(Response: TWebResponse);~begin~  try~    Beep;~  except~    on E: Exception do~      Response.Content := ''Error in '' + ClassName;~  end;~end;|-', '|')]
    [TestCase('TextOutsideHandler', 'exception-text-in-response|procedure P(Response: TWebResponse; Mail: TMail);~begin~  Response.Content := ''Text: '' + Mail.Message;~end;|-', '|')]
    [TestCase('NilVerb', 'process-bare-exe-name|procedure P;~begin~  ShellExecute(0, nil, ''notepad.exe'', nil, nil, 1);~end;|7', '|')]
    [TestCase('CastNames', 'process-bare-exe-name|procedure P;~begin~  ShellExecute(0, ''open'', PChar(''notepad.exe''), nil, nil, 1);~  WinExec(PAnsiChar(''notepad.exe''), 1);~end;|7 8', '|')]
    [TestCase('RootedAndDocument', 'process-bare-exe-name|procedure P;~begin~  ShellExecute(0, nil, ''C:\Tools\a.exe'', nil, nil, 1);~  ShellExecute(0, nil, PChar(''readme.txt''), nil, nil, 1);~end;|-', '|')]
    [TestCase('AdoOpen', 'empty-db-password|procedure P(Connection: TADOConnection);~begin~  Connection.Open(''sa'', '''');~end;|7', '|')]
    [TestCase('AdoOpenIntegrated', 'empty-db-password|procedure P(Connection: TADOConnection; Doc: TDoc);~begin~  Connection.Open('''', '''');~  Doc.Open(''file'', '''');~end;|-', '|')]
    [TestCase('FtpInFront', 'cleartext-protocol|procedure P(Http: THTTPClient; const N: string);~begin~  Http.Get(''ftp://files.example.com/'' + N);~end;|7', '|')]
    [TestCase('SftpAndLocal', 'cleartext-protocol|procedure P(Http: THTTPClient; const N: string);~begin~  Http.Get(''sftp://files.example.com/'' + N);~  Http.Get(''ftp://localhost/'' + N);~  Http.Get(N + ''ftp://x'');~end;|-', '|')]
    [TestCase('NumberInFront', 'sizeof-pointer-assumption|function F: Boolean;~begin~  Result := 8 = SizeOf(Pointer);~end;|7', '|')]
    [TestCase('TwoSizes', 'sizeof-pointer-assumption|function F: Boolean;~begin~  Result := (SizeOf(Pointer) = SizeOf(Integer)) or (4 = SizeOf(Integer));~end;|-', '|')]
    [TestCase('IndyKey', 'hardcoded-crypto-key|procedure P(H: TIdHMACSHA256);~begin~  H.Key := ToBytes(''k9!mQ2#zT7pL'');~end;|7', '|')]
    [TestCase('IndyKeyFromParameter', 'hardcoded-crypto-key|procedure P(H: TIdHMACSHA256; const K: string);~begin~  H.Key := ToBytes(K);~end;|-', '|')]
    [TestCase('SqlTrimmedFirst', 'sql-add-without-clear|procedure P(X: Integer);~var N: Integer;~begin~  while FQry.SQL.Count > 3 do FQry.SQL.Delete(3);~  FQry.SQL.Add(''and 1 = 1'');~  FQry.Open;~end;|-', '|')]
    [TestCase('SqlAddFirst', 'sql-add-without-clear|procedure P(X: Integer);~begin~  FQry.SQL.Add(''select 1 from T'');~  FQry.Open;~end;|7', '|')]
    [TestCase('FailAfterLeavingHandler', 'dunitx-expected-exception-without-fail|type~  [TestFixture]~  TT = class~    [Test] procedure A;~  end;~procedure TT.A;~begin~  try~    Beep;~  except~    on X: EConvertError do begin Assert.IsTrue(True); Exit; end;~  end;~  Assert.Fail(''not raised'');~end;|-', '|')]
    [TestCase('NoFailAfterLeavingHandler', 'dunitx-expected-exception-without-fail|type~  [TestFixture]~  TT = class~    [Test] procedure A;~  end;~procedure TT.A;~begin~  try~    Beep;~  except~    on X: EConvertError do begin Assert.IsTrue(True); Exit; end;~  end;~  Beep;~end;|12', '|')]
    procedure Variant(const pRule, pText, pLines: string);
    /// <summary>The rule reports exactly these lines of a form unit; the kind of its field is written as pKind in the .dfm.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pKind">Property line of field QTotal, empty for a data field.</param>
    /// <param name="pText">Statements of the OnCalcFields handler, the first on line 18.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('OldCalculated', 'oncalcfields-sets-datafield|Calculated = True|QTotal.Value := 1;|-', '|')]
    [TestCase('OldLookup', 'oncalcfields-sets-datafield|Lookup = True|QTotal.Value := 1;|-', '|')]
    [TestCase('NewCalculated', 'oncalcfields-sets-datafield|FieldKind = fkCalculated|QTotal.Value := 1;|-', '|')]
    [TestCase('DataField', 'oncalcfields-sets-datafield||QTotal.Value := 1;|18', '|')]
    [TestCase('NotCalculated', 'oncalcfields-sets-datafield|Calculated = False|QTotal.Value := 1;|18', '|')]
    [TestCase('OldCalculatedReadFirst', 'calc-field-read-before-calculated|Calculated = True|QTotal.Value := QTotal.Value + 1;|18', '|')]
    [TestCase('DataFieldReadFirst', 'calc-field-read-before-calculated||QTotal.Value := QTotal.Value + 1;|-', '|')]
    procedure CalcHandler(const pRule, pKind, pText, pLines: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: address-of-local-returned
// positive-control: cleartext-protocol
// positive-control: empty-db-password
// positive-control: epsilon-too-small
// positive-control: exception-text-in-response
// positive-control: fixed-random-seed
// positive-control: hardcoded-crypto-key
// positive-control: monitor-wait-not-in-loop
// positive-control: process-bare-exe-name
// positive-control: sizeof-pointer-assumption
// positive-control: sql-add-without-clear
// positive-control: dunitx-expected-exception-without-fail
// positive-control: oncalcfields-sets-datafield
// positive-control: calc-field-read-before-calculated
const
  HEAD = 'unit U;~interface~uses System.SysUtils, System.Classes, System.Math, System.SyncObjs;~implementation~';
  NO_LINES = '-';
  FORM_UNIT = 'unit U;~interface~uses Vcl.Forms, Data.DB, Datasnap.DBClient;~type~  TF = class(TForm)~    Q: TClientDataSet;~    QTotal: TFloatField;~' +
    '    procedure QCalcFields(DataSet: TDataSet);~  end;~var~  F: TF;~implementation~{$R *.dfm}~procedure TF.QCalcFields(DataSet: TDataSet);~' +
    '~~begin~  %s~end;~end.~';
  FORM_DFM = 'object F: TF~  object Q: TClientDataSet~    OnCalcFields = QCalcFields~    object QTotal: TFloatField~      FieldName = ''Total''~' +
    '      %s~    end~  end~end~';

procedure TDLTV300R7Test.Setup;
begin
  FWork:= TDLWorkDir.New('v300r7');
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), '{}', TEncoding.ASCII);
end;

procedure TDLTV300R7Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV300R7Test.Check(const pRule, pSource, pLines: string);
begin
  var Source: string:= TPath.Combine(FWork, 'U.pas');
  TFile.WriteAllText(Source, pSource.Replace('~', #13#10), TEncoding.ASCII);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint', Source, '--library-db', 'none', '--json', '--rule', pRule,
    '--config', TPath.Combine(FWork, 'lint.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Lines:= Lines + [Item.StartLine.ToString];
  Assert.AreEqual(pLines, if Lines = nil then NO_LINES else string.Join(' ', Lines));
end;

procedure TDLTV300R7Test.Variant(const pRule, pText, pLines: string);
begin
  Check(pRule, HEAD + pText + '~end.~', pLines);
end;

procedure TDLTV300R7Test.CalcHandler(const pRule, pKind, pText, pLines: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'U.dfm'), Format(FORM_DFM, [pKind]).Replace('~', #13#10), TEncoding.ASCII);
  Check(pRule, Format(FORM_UNIT, [pText]), pLines);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLTV300R7Test);

end.
