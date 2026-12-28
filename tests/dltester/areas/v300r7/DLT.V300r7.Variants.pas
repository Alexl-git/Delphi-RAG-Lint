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
    /// <param name="pText">The routine, ~ for a line break, <AD> and <B5> for these two characters; line 1 of it is line 5 of the unit.</param>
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
    [TestCase('StartValueOfOtherBranch', 'start-value-lost-in-trygetvalue|function F(M: TDictionary<Integer, Integer>; K: Integer): Integer;~begin~  if K = 1 then~    Result := 5~  else~    M.TryGetValue(K, Result);~end;|-', '|')]
    [TestCase('StartValueOfOtherCase', 'start-value-lost-in-trygetvalue|function F(M: TDictionary<Integer, Integer>; K: Integer): Integer;~begin~  case K of~    1: Result := 5;~    2: M.TryGetValue(K, Result);~  end;~end;|-', '|')]
    [TestCase('StartValueBeforeIf', 'start-value-lost-in-trygetvalue|function F(M: TDictionary<Integer, Integer>; K: Integer): Integer;~begin~  Result := 5;~  if K = 1 then~    Beep~  else~    M.TryGetValue(K, Result);~end;|11', '|')]
    [TestCase('SeedOfHash', 'seeded-csprng|procedure P(Hash: TMyHash);~begin~  Hash.Seed := 1;~end;|-', '|')]
    [TestCase('SeedOfGenerator', 'seeded-csprng|procedure P(Rng: TMyRandom);~begin~  Rng.Seed := 1;~end;|7', '|')]
    [TestCase('IndexReturnedToCaller', 'ota-notifier-not-removed|uses ToolsAPI;~function F(S: IOTAWizardServices; W: IOTAWizard): Integer;~begin~  Result := S.AddWizard(W);~end;|-', '|')]
    [TestCase('IndexRemovedByWrapper', 'ota-notifier-not-removed|uses ToolsAPI;~var N: Integer;~procedure P(S: TServices; W: IOTANotifier);~begin~  N := S.AddNotifier(W);~end;~procedure Q(S: TServices);~begin~  S.RemoveNotifierIfNecessary(N);~end;|-', '|')]
    [TestCase('IndexNeverRemoved', 'ota-notifier-not-removed|uses ToolsAPI;~var N: Integer;~procedure P(S: TServices; W: IOTANotifier);~begin~  N := S.AddNotifier(W);~end;|9', '|')]
    [TestCase('CloseTwoLevels', 'same-call-twice-in-a-row|procedure P(B: TBuilder);~begin~  B.CloseGroup;~  B.CloseGroup;~end;|-', '|')]
    [TestCase('CloseTwice', 'same-call-twice-in-a-row|procedure P(B: TDataSet);~begin~  B.Close;~  B.Close;~end;|8', '|')]
    [TestCase('SizeInsideWrittenText', 'raw-record-write|type~  TR = record~    A: Byte;~    B: Integer;~  end;~procedure P(var F: TextFile; Q: PByte);~begin~  Write(F, ''x'', TObject(Q + SizeOf(TR)).ClassName);~end;|-', '|')]
    [TestCase('RecordWritten', 'raw-record-write|type~  TR = record~    A: Byte;~    B: Integer;~  end;~procedure P(S: TStream; var R: TR);~begin~  S.Write(R, SizeOf(TR));~end;|12', '|')]
    [TestCase('HalfOfTwoByteLetter', 'invisible-char|const~  A = ''<B5><AD><B5>'';|-', '|')]
    [TestCase('SoftHyphen', 'invisible-char|const~  A = ''a<AD>b'';|6', '|')]
    [TestCase('FreeOfFound', 'nil-returning-call-dereferenced|procedure P(C: TComponent);~begin~  C.FindComponent(''A'').Free;~end;|-', '|')]
    [TestCase('NameOfFound', 'nil-returning-call-dereferenced|procedure P(C: TComponent);~begin~  C.FindComponent(''A'').Name := ''B'';~end;|7', '|')]
    [TestCase('LineTakenByGetNextLine', 'loop-condition-invariant|procedure P(Q: TIBCStatistics);~begin~  while not Q.Eof do begin~    Writeln(Q.GetNextLine);~  end;~end;|-', '|')]
    [TestCase('NothingTaken', 'loop-condition-invariant|procedure P(Q: TDataSet);~begin~  while not Q.Eof do begin~    Writeln(Q.RecNo);~  end;~end;|7', '|')]
    [TestCase('ReadBackAfterSetter', 'swap-without-temp|procedure P(X: TEdit; V: Integer);~begin~  X.Width := V;~  V := X.Width;~end;|-', '|')]
    [TestCase('TwoVariables', 'swap-without-temp|procedure P(X, Y: Integer);~begin~  X := Y;~  Y := X;~end;|8', '|')]
    [TestCase('LockGivenToCondition', 'wait-while-holding-lock|procedure P(L: TCriticalSection; C: TConditionVariableCS);~begin~  L.Enter;~  C.WaitFor(L, 100);~  Sleep(0);~  L.Leave;~end;|-', '|')]
    [TestCase('SleepUnderLock', 'wait-while-holding-lock|procedure P(L: TCriticalSection);~begin~  L.Enter;~  Sleep(5);~  L.Leave;~end;|8', '|')]
    [TestCase('CookieCopied', 'cookie-without-secure|procedure P(C: TCookie);~begin~  Response.Cookies.Add(C);~end;|-', '|')]
    [TestCase('CookieNew', 'cookie-without-secure|procedure P;~begin~  Response.Cookies.Add.Name := ''A'';~end;|7', '|')]
    [TestCase('AddressAndId', 'cleartext-transport|procedure P(H: THTTPClient; const S: string);~begin~  H.Get(''http://api.example.com/user/'' + S);~end;|7', '|')]
    [TestCase('LocalAddressAndId', 'cleartext-transport|procedure P(H: THTTPClient; const S: string);~begin~  H.Get(''http://localhost/user/'' + S);~end;|-', '|')]
    [TestCase('NotInBrackets', 'redundant-not-not|function F(A: Boolean): Boolean;~begin~  Result := not (not A);~end;|7', '|')]
    [TestCase('NotOfTwo', 'redundant-not-not|function F(A, B: Boolean): Boolean;~begin~  Result := not (not A and B);~end;|-', '|')]
    [TestCase('StringHelperToLower', 'uppercase-compare-always-false|function F(const S: string): Boolean;~begin~  Result := S.ToLower = ''Abc'';~end;|7', '|')]
    [TestCase('StringHelperMatches', 'uppercase-compare-always-false|function F(const S: string): Boolean;~begin~  Result := S.ToLower = ''abc'';~end;|-', '|')]
    [TestCase('CompareToOne', 'compare-result-equals-literal|function F(const A, B: string): Boolean;~begin~  Result := A.CompareTo(B) = 1;~end;|7', '|')]
    [TestCase('CompareToZero', 'compare-result-equals-literal|function F(const A, B: string): Boolean;~begin~  Result := A.CompareTo(B) = 0;~end;|-', '|')]
    [TestCase('CookieByType', 'cookie-not-secure|procedure P(C: TCookie);~begin~  C.Secure := False;~end;|7', '|')]
    [TestCase('NoCookie', 'cookie-not-secure|procedure P(C: TSession);~begin~  C.Secure := False;~end;|-', '|')]
    [TestCase('ScriptMayRead', 'cookie-not-httponly|procedure P(C: TCookie);~begin~  C.HttpOnly := False;~end;|7', '|')]
    [TestCase('RsaObjectKeySize', 'rsa-key-too-short|procedure P(Rsa: TRsaKey);~begin~  Rsa.KeySize := 1024;~end;|7', '|')]
    [TestCase('RsaObjectLongKey', 'rsa-key-too-short|procedure P(Rsa: TRsaKey; T: TTraversal);~begin~  Rsa.KeySize := 3072;~  T.Size := 1024;~end;|-', '|')]
    [TestCase('FreeEndsBranchOfTry', 'double-free|procedure P(A: Integer);~var L: TStringList;~begin~  L := TStringList.Create;~  try~    if A = 1 then L.Add(''A'')~    else begin~      L.Free;~    end;~  except~    L.Free;~  end;~end;|-', '|')]
    [TestCase('FreeAndExitInTry', 'double-free|procedure P(A: Integer);~var L: TStringList;~begin~  L := TStringList.Create;~  try~    if A = 1 then begin~      L.Free;~      Exit;~    end;~    L.Add(''A'');~  except~    L.Free;~    raise;~  end;~end;|-', '|')]
    [TestCase('WorkAfterFreeInTry', 'double-free|procedure P(A: Integer);~var L: TStringList;~begin~  L := TStringList.Create;~  try~    L.Free;~    Writeln(1 div A);~  except~    L.Free;~  end;~end;|13', '|')]
    [TestCase('AssignInheritsFrom', 'assign-override-unsafe-cast|type TO1 = class(TPersistent)~    F: Integer;~    procedure Assign(Source: TPersistent); override;~  end;~procedure TO1.Assign(Source: TPersistent);~begin~  if Source.InheritsFrom(TO1) then F := TO1(Source).F~  else inherited;~end;|-', '|')]
    [TestCase('HeaderOfFlags', 'tls-verification-disabled|const~  INTERNET_FLAG_IGNORE_CERT_CN_INVALID = 1;~  SECURITY_FLAG_IGNORE_UNKNOWN_CA = 2;~  MASK = INTERNET_FLAG_IGNORE_CERT_CN_INVALID or SECURITY_FLAG_IGNORE_UNKNOWN_CA;|-', '|')]
    [TestCase('FlagUsed', 'tls-verification-disabled|procedure P(var F: Cardinal);~begin~  F := F or SECURITY_FLAG_IGNORE_UNKNOWN_CA;~end;|7', '|')]
    [TestCase('FlagDeclaredAndUsed', 'tls-verification-disabled|const~  SECURITY_FLAG_IGNORE_UNKNOWN_CA = 2;~procedure P(var F: Cardinal);~begin~  F := F or SECURITY_FLAG_IGNORE_UNKNOWN_CA;~end;|9', '|')]
    [TestCase('HasCertificate', 'tls-verification-disabled|function HasPeerCertificate: Boolean;~begin~  Result := True;~end;|-', '|')]
    [TestCase('FillOfOwnRecord', 'wrong-size-memory-op|procedure P;~var S: TFakeString;~begin~  FillChar(S, SizeOf(S), 0);~end;|-', '|')]
    [TestCase('FillOfAnsiString', 'wrong-size-memory-op|procedure P;~var S: AnsiString;~begin~  FillChar(S, SizeOf(S), 0);~end;|8', '|')]
    [TestCase('BothHalvesTaken', 'nativeint-truncation|function H(P: NativeInt): Integer;~begin~  Result := Integer(P) xor Integer(P shr 32);~end;|-', '|')]
    [TestCase('HighHalfLost', 'nativeint-truncation|function H(P: NativeInt): Integer;~begin~  Result := Integer(P);~end;|7', '|')]
    [TestCase('AttributeNoGuid', 'guid-on-generic-interface|type~  IA<T> = interface~    [HPPGEN(''x'')]~    function G: T;~  end;|-', '|')]
    [TestCase('GuidOfGeneric', 'guid-on-generic-interface|type~  IA<T> = interface~    [''{0C6C22BE-DBFD-4EBE-9E32-6E4BBA8AC382}'']~    function G: T;~  end;|6', '|')]
    [TestCase('PasswordWriteOnly', 'write-only-property|type~  TA = class~  private~    FP: string;~  public~    property Password: string write FP;~  end;|-', '|')]
    [TestCase('NameWriteOnly', 'write-only-property|type~  TA = class~  private~    FP: string;~  public~    property FileName: string write FP;~  end;|10', '|')]
    [TestCase('IfThenPathOnly', 'ifthen-both-branches|function F(const S: string): string;~begin~  Result := IfThen(S <> '''', ExtractFilePath(S), ''x'');~end;|-', '|')]
    [TestCase('CipherIdOfHeader', 'weak-cipher|const~  ALG_CLASS_DATA_ENCRYPT = 3;~  CALG_RC4 = ALG_CLASS_DATA_ENCRYPT or 1;|-', '|')]
    [TestCase('CipherFunctionPointer', 'weak-cipher|procedure P;~begin~  EVP_des_ede3_cbc := EVP_des_ede3_cbc_func;~end;|-', '|')]
    [TestCase('ZeroInFront', 'unsigned-compare-always-true|function F(A: Cardinal): Boolean;~begin~  Result := 0 <= A;~end;|7', '|')]
    [TestCase('ZeroInFrontSigned', 'unsigned-compare-always-true|function F(A: Integer; B: Cardinal): Boolean;~begin~  Result := (0 <= A) and (0 < B);~end;|-', '|')]
    [TestCase('PaddingNumber', 'rsa-weak-padding|procedure P(N: Integer; A, B: PByte; K: Pointer);~begin~  RSA_public_encrypt(N, A, B, K, 1);~end;|7', '|')]
    [TestCase('PaddingNumberOaep', 'rsa-weak-padding|procedure P(N: Integer; A, B: PByte; K: Pointer);~begin~  RSA_public_encrypt(N, A, B, K, 4);~  RSA_private_encrypt(N, A, B, K, 1);~end;|-', '|')]
    [TestCase('LoopVariableInTask', 'task-captures-modified-local|procedure P;~var I: Integer;~begin~  for I := 1 to 3 do~    TTask.Run(procedure begin Writeln(I); end);~end;|9', '|')]
    [TestCase('LoopVariableWaitedFor', 'task-captures-modified-local|procedure P;~var I: Integer;~begin~  for I := 1 to 3 do~    TTask.Run(procedure begin Writeln(I); end).Wait;~end;|-', '|')]
    [TestCase('OtherLocalInTask', 'task-captures-modified-local|procedure P(N: Integer);~var I, K: Integer;~begin~  K := N;~  for I := 1 to 3 do~    TTask.Run(procedure begin Writeln(K); end);~end;|-', '|')]
    [TestCase('AssignedBeforeStart', 'task-captures-modified-local|procedure P;~var T: TThread; N: Integer;~begin~  T := TThread.CreateAnonymousThread(procedure begin Writeln(N); end);~  N := 1;~  T.Start;~end;|-', '|')]
    [TestCase('AssignedAfterStart', 'task-captures-modified-local|procedure P;~var T: TThread; N: Integer;~begin~  T := TThread.CreateAnonymousThread(procedure begin Writeln(N); end);~  T.Start;~  N := 1;~end;|8', '|')]
    [TestCase('LocalOfInnerMethod', 'task-captures-modified-local|procedure P;~var I: Integer;~begin~  TTask.Run(procedure begin TThread.Queue(nil, procedure var I: Integer; begin I := 2; Writeln(I); end); end);~  I := 1;~  Writeln(I);~end;|-', '|')]
    [TestCase('CipherIdUsed', 'weak-cipher|procedure P(H: Integer; out K: Integer);~begin~  CryptDeriveKey(H, CALG_RC4, H, 0, K);~end;|7', '|')]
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
    [TestCase('OldCalculatedReadFirst', 'calc-field-read-before-calculated|Calculated = True|if QTotal.Value = 0 then Beep;~  QTotal.Value := 1;|18', '|')]
    [TestCase('CalculatedReadInFirstWrite', 'calc-field-read-before-calculated|Calculated = True|QTotal.Value := QTotal.Value + 1;|18', '|')]
    [TestCase('CalculatedReadInSecondWrite', 'calc-field-read-before-calculated|Calculated = True|QTotal.Value := 1;~  QTotal.Value := QTotal.Value + 1;|-', '|')]
    [TestCase('CalculatedReadAfterElse', 'calc-field-read-before-calculated|Calculated = True|if Tag = 0 then QTotal.Value := 1 else QTotal.Value := QTotal.Value + 1;|-', '|')]
    [TestCase('DataFieldReadFirst', 'calc-field-read-before-calculated||if QTotal.Value = 0 then Beep;~  QTotal.Value := 1;|-', '|')]
    procedure CalcHandler(const pRule, pKind, pText, pLines: string);
    /// <summary>The rule reports exactly these lines of a form and its unit, with a library that holds the VCL and FireMonkey.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pUses">The uses clause of the unit.</param>
    /// <param name="pField">A field of the form class; it stands on line 6.</param>
    /// <param name="pResource">The resource line of the unit.</param>
    /// <param name="pObjects">The lines of the form file behind the first.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('HandlerMissing', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;|{$R *.dfm}|  OnCreate = FormCreate|2', '|')]
    [TestCase('HandlerMissingShortUnit', 'dfm-event-handler-missing|Forms|A: Integer;|{$R *.dfm}|  OnCreate = FormCreate|2', '|')]
    [TestCase('HandlerOfAncestor', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;|{$R *.dfm}|  OnCreate = DoOpen|-', '|')]
    [TestCase('ColorAndSwitch', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;|{$R *.dfm}|  Digital.OnColor = clYellow~  OnTop = True|-', '|')]
    [TestCase('EnumerationValue', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;|{$R *.dfm}|  OnError = etmStayIn|-', '|')]
    [TestCase('LowerCaseHandler', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;|{$R *.dfm}|  OnClick = btnOpenClick|2', '|')]
    [TestCase('DeclaredUnderDefine', 'dfm-event-handler-missing|Vcl.Forms|A: Integer;~{$IFDEF NEVERSET}~procedure DoOpen;~{$ENDIF}|{$R *.dfm}|  OnCreate = DoOpen|-', '|')]
    [TestCase('HandlerOfOtherFramework', 'dfm-event-handler-missing|FMX.Forms|A: Integer;|{$R *.dfm}|  OnCreate = DoOpen|2', '|')]
    [TestCase('HandlerFrameworkUnknown', 'dfm-event-handler-missing|Other|A: Integer;|{$R *.dfm}|  OnCreate = FormCreate|-', '|')]
    [TestCase('FieldOfOtherClass', 'form-field-type-mismatch|Vcl.Forms|A: TEdit;|{$R *.dfm}|  object A: TMemo~  end|6', '|')]
    [TestCase('FieldOfAncestorClass', 'form-field-type-mismatch|Vcl.Forms|A: TCustomEdit;|{$R *.dfm}|  object A: TMemo~  end|-', '|')]
    [TestCase('FieldNamedAsForm', 'form-field-type-mismatch|Vcl.Forms|F: TMemo;|{$R *.dfm}|  object F: TMemo~  end|-', '|')]
    [TestCase('ResourceInComment', 'form-resource-missing|Vcl.Forms|A: Integer;|{ $R *.dfm}|  Caption = ''x''|5', '|')]
    [TestCase('ResourceThere', 'form-resource-missing|Vcl.Forms|A: Integer;|{$R *.dfm }|  Caption = ''x''|-', '|')]
    procedure TwoFrameworks(const pRule, pUses, pField, pResource, pObjects, pLines: string);
    /// <summary>A lost object of a well-known class is reported without any library index; the uses clause has to name its unit.</summary>
    /// <param name="pUses">Uses clause of the unit.</param>
    /// <param name="pText">Implementation part, ~ for a new line.</param>
    /// <param name="pLines">Lines of the findings, - for none.</param>
    [Test]
    [TestCase('StringListLost', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''x'');~  L.Sorted := True;~end;|8', '|')]
    [TestCase('StringListScopedUnit', 'System.Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''x'');~end;|8', '|')]
    [TestCase('StringListFreed', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    L.Add(''x'');~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('StringListHandedOver', 'Classes|procedure P(R: TList);~var L: TStringList;~begin~  L := TStringList.Create;~  R.Add(L);~end;|-', '|')]
    [TestCase('ListOfUnknownUnit', 'MyLists|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''x'');~end;|-', '|')]
    [TestCase('StreamLost', 'Classes|procedure P(const N: string);~var S: TFileStream;~begin~  S := TFileStream.Create(N, 0);~  S.Position := 0;~end;|8', '|')]
    [TestCase('IniFileLost', 'IniFiles|procedure P;~var F: TIniFile;~begin~  F := TIniFile.Create(''a.ini'');~  F.WriteString(''a'', ''b'', ''c'');~end;|8', '|')]
    [TestCase('GenericListLost', 'System.Generics.Collections|procedure P;~var L: TList<Integer>;~begin~  L := TList<Integer>.Create;~  L.Add(1);~end;|8', '|')]
    [TestCase('ConstructedAndLost', 'Classes|procedure P;~begin~  TStringList.Create;~end;|7', '|')]
    [TestCase('ThreadFreesItself', 'Classes|type~  TT = class(TThread)~  end;~procedure P;~var T: TT;~begin~  T := TT.Create(False);~  T.Resume;~end;|-', '|')]
    [TestCase('OwnListLost', 'Classes|type~  TNames = class(TStringList)~  end;~procedure P;~var L: TNames;~begin~  L := TNames.Create;~  L.Add(''x'');~end;|11', '|')]
    [TestCase('FormWithoutOwner', 'Classes, Forms|type~  TF = class(TForm)~  end;~procedure P;~var F: TF;~begin~  F := TF.Create(nil);~  F.ShowModal;~end;|11', '|')]
    [TestCase('FormWithOwner', 'Classes, Forms|type~  TF = class(TForm)~  end;~procedure P;~var F: TF;~begin~  F := TF.Create(Application);~  F.ShowModal;~end;|-', '|')]
    [TestCase('FreedByWithInCallee', 'Classes|procedure Done(S: TList);~begin~  with S do~  begin~    Clear;~    Free;~  end;~end;~procedure P;~var L: TList;~begin~  L := TList.Create;~  L.Add(nil);~  Done(L);~end;|-', '|')]
    [TestCase('OnlyReadByWithInCallee', 'Classes|procedure Show(S: TList);~begin~  with S do~    Clear;~end;~procedure P;~var L: TList;~begin~  L := TList.Create;~  L.Add(nil);~  Show(L);~end;|13', '|')]
    [TestCase('FormShown', 'Classes, Forms|type~  TF = class(TForm)~  end;~procedure P;~var F: TF;~begin~  F := TF.Create(nil);~  F.Show;~end;|-', '|')]
    [TestCase('ButtonWithParent', 'Classes, Controls, StdCtrls|procedure P(W: TWinControl);~var B: TButton;~begin~  B := TButton.Create(nil);~  B.Parent := W;~end;|-', '|')]
    procedure NoLibrary(const pUses, pText, pLines: string);
    /// <summary>A data module that reaches the form variable of another unit is reported without a library index, also when the form
    /// descends from a form class of a well-known third-party library.</summary>
    /// <param name="pBase">The ancestor of the form class.</param>
    /// <param name="pLines">The reported lines of the data module's unit, '-' for none.</param>
    [Test]
    [TestCase('PlainForm', 'TForm,11')]
    [TestCase('RibbonForm', 'TdxRibbonForm,11')]
    [TestCase('UnknownBase', 'TOtherThing,-')]
    procedure FormOfModule(const pBase, pLines: string);
    /// <summary>What a rule says about one unit when no library index is there: no false finding because an ancestor or a routine of the
    /// library is unknown, and the true finding stays.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pText">The unit after its uses clause, '~' for a line end.</param>
    /// <param name="pLines">The reported lines, '-' for none.</param>
    [Test]
    [TestCase('FormByApplication', 'read-never-assigned|procedure CreateForm(A, B: Integer);~procedure P;~implementation~procedure CreateForm(A, B: Integer);~begin~end;~procedure P;~begin~  Application.CreateForm(TF, F);~  F.Show;~end;|-', '|')]
    [TestCase('FormNeverMade', 'read-never-assigned|procedure P;~implementation~procedure P;~begin~  F.Show;~end;|8', '|')]
    [TestCase('WithOnOwnedForm', 'with-on-temporary|procedure P;~implementation~constructor TF.Create(AOwner: TComponent);~begin~  inherited;~end;~procedure P;~begin~  with TF.Create(Application) do~    Show;~end;|-', '|')]
    [TestCase('WithOnFormWithoutOwner', 'with-on-temporary|procedure P;~implementation~constructor TF.Create(AOwner: TComponent);~begin~  inherited;~end;~procedure P;~begin~  with TF.Create(nil) do~    Show;~end;|17', '|')]
    [TestCase('WithOnOwnedScroller', 'with-on-temporary|type~  TS = class(TScrollingWinControl)~    constructor Create(AOwner: TComponent); override;~  end;~procedure P;~implementation~constructor TS.Create(AOwner: TComponent);~begin~  inherited;~end;~procedure P;~begin~  with TS.Create(Application) do~    Tag := 1;~end;|-', '|')]
    procedure FormWithoutLibrary(const pRule, pText, pLines: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

// positive-control: object-leak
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
// positive-control: start-value-lost-in-trygetvalue
// positive-control: seeded-csprng
// positive-control: ota-notifier-not-removed
// positive-control: same-call-twice-in-a-row
// positive-control: raw-record-write
// positive-control: invisible-char
// positive-control: weak-cipher
// positive-control: nativeint-truncation
// positive-control: guid-on-generic-interface
// positive-control: write-only-property
// positive-control: double-free
// positive-control: assign-override-unsafe-cast
// positive-control: tls-verification-disabled
// positive-control: wrong-size-memory-op
// positive-control: rsa-key-too-short
// positive-control: swap-without-temp
// positive-control: wait-while-holding-lock
// positive-control: cookie-without-secure
// positive-control: cleartext-transport
// positive-control: redundant-not-not
// positive-control: uppercase-compare-always-false
// positive-control: compare-result-equals-literal
// positive-control: cookie-not-secure
// positive-control: cookie-not-httponly
// positive-control: loop-condition-invariant
// positive-control: nil-returning-call-dereferenced
// positive-control: dunitx-expected-exception-without-fail
// positive-control: oncalcfields-sets-datafield
// positive-control: calc-field-read-before-calculated
// positive-control: unsigned-compare-always-true
// positive-control: rsa-weak-padding
// positive-control: task-captures-modified-local
// positive-control: dfm-event-handler-missing
// positive-control: form-field-type-mismatch
// positive-control: form-resource-missing
const
  HEAD = 'unit U;~interface~uses System.SysUtils, System.Classes, System.Math, System.SyncObjs;~implementation~';
  NO_LINES = '-';
  FORM_UNIT = 'unit U;~interface~uses Vcl.Forms, Data.DB, Datasnap.DBClient;~type~  TF = class(TForm)~    Q: TClientDataSet;~    QTotal: TFloatField;~' +
    '    procedure QCalcFields(DataSet: TDataSet);~  end;~var~  F: TF;~implementation~{$R *.dfm}~procedure TF.QCalcFields(DataSet: TDataSet);~' +
    '~~begin~  %s~end;~end.~';
  FORM_DFM = 'object F: TF~  object Q: TClientDataSet~    OnCalcFields = QCalcFields~    object QTotal: TFloatField~      FieldName = ''Total''~' +
    '      %s~    end~  end~end~';
  FRAME_UNIT = 'unit U;~interface~uses %s;~type~  TF = class(TForm)~    %s~  end;~var~  F: TF;~implementation~%s~end.~';
  FRAME_DFM = 'object F: TF~%s~end~';
  LIB_SYSTEM = 'unit System;~interface~type~  TObject = class~  end;~implementation~end.~';
  LIB_VCL = 'unit Vcl.Forms;~interface~type~  TForm = class;~  TCustomEdit = class(TObject)~  end;~  TEdit = class(TCustomEdit)~  end;~' +
    '  TMemo = class(TCustomEdit)~  end;~  TForm = class(TObject)~    procedure DoOpen(Sender: TObject);~  end;~implementation~procedure TForm.DoOpen(Sender: TObject);~begin~end;~end.~';
  LIB_FMX = 'unit FMX.Forms;~interface~type~  TEdit = class(TObject)~  end;~  TMemo = class(TObject)~  end;~  TForm = class(TObject)~  end;~implementation~end.~';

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
  TFile.WriteAllBytes(Source, TEncoding.UTF8.GetBytes(pSource.Replace('~', #13#10).Replace('<AD>', #$AD).Replace('<B5>', #$B5)));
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

procedure TDLTV300R7Test.TwoFrameworks(const pRule, pUses, pField, pResource, pObjects, pLines: string);

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(FWork, pName), pText.Replace('~', #13#10), TEncoding.ASCII);
  end;

begin
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'app'));
  Put('lib\System.pas', LIB_SYSTEM);
  Put('lib\Vcl.Forms.pas', LIB_VCL);
  Put('lib\FMX.Forms.pas', LIB_FMX);
  Put('app\U.pas', Format(FRAME_UNIT, [pUses, pField, pResource]));
  Put('app\U.dfm', Format(FRAME_DFM, [pObjects]));
  TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', TPath.Combine(FWork, 'lib.sqlite'), '--library-db', 'none'], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'app'), '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite'),
    '--json', '--rule', pRule, '--config', TPath.Combine(FWork, 'lint.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint-all gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Lines:= Lines + [Item.StartLine.ToString];
  Assert.AreEqual(pLines, if Lines = nil then NO_LINES else string.Join(' ', Lines));
end;

procedure TDLTV300R7Test.NoLibrary(const pUses, pText, pLines: string);
begin
  var Source: string:= TPath.Combine(FWork, 'U.pas');
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  TFile.WriteAllText(Source, ('unit U;~interface~uses ' + pUses + ';~implementation~' + pText + '~end.~').Replace('~', #13#10), TEncoding.ASCII);
  TDLEngine.Run(['index', Source, '--db', Db, '--library-db', 'none'], FWork);
  var Found: TDLFindings;
  TDLProcess.PlainDefaults:= True; { object-leak alone, without the maybe- rule the tester adds }
  try
    Found:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--rule', 'object-leak',
      '--config', TPath.Combine(FWork, 'lint.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
  Assert.IsTrue(Found.Parsed, 'lint-all gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = 'object-leak' then Lines:= Lines + [Item.StartLine.ToString];
  Assert.AreEqual(pLines, if Lines = nil then NO_LINES else string.Join(' ', Lines));
end;

procedure TDLTV300R7Test.FormWithoutLibrary(const pRule, pText, pLines: string);
const
  HEAD_OF_FORM = 'unit U;~interface~uses Classes, Forms;~type~  TF = class(TForm)~    constructor Create(AOwner: TComponent); override;~  end;~var F: TF;~';
begin
  var Source: string:= TPath.Combine(FWork, 'U.pas');
  var Db: string:= TPath.Combine(FWork, 'f.sqlite');
  TFile.WriteAllText(Source, (HEAD_OF_FORM + pText + '~end.~').Replace('~', #13#10), TEncoding.ASCII);
  TDLEngine.Run(['index', Source, '--db', Db, '--library-db', 'none'], FWork);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--rule', pRule,
    '--config', TPath.Combine(FWork, 'lint.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint-all gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Lines:= Lines + [Item.StartLine.ToString];
  Assert.AreEqual(pLines, if Lines = nil then NO_LINES else string.Join(' ', Lines));
end;

procedure TDLTV300R7Test.FormOfModule(const pBase, pLines: string);
const
  MODULE = 'unit M;~interface~uses System.Classes, U;~type~  TM = class(TDataModule)~    procedure Go;~  end;~implementation~' +
    'procedure TM.Go;~begin~  F.Caption := ''x'';~end;~end.~';
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  var Db: string:= TPath.Combine(FWork, 'm.sqlite');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'U.pas'), ('unit U;~interface~uses Forms;~type~  TF = class(' + pBase + ')~  end;~var F: TF;~implementation~end.~')
    .Replace('~', #13#10), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Src, 'M.pas'), MODULE.Replace('~', #13#10), TEncoding.ASCII);
  TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], FWork);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--rule', 'datamodule-form-global',
    '--config', TPath.Combine(FWork, 'lint.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint-all gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = 'datamodule-form-global' then Lines:= Lines + [Item.StartLine.ToString];
  Assert.AreEqual(pLines, if Lines = nil then NO_LINES else string.Join(' ', Lines));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300R7Test);

end.
