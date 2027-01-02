unit DLT.V320rules.OldCopy;

/// <summary>2.20 RULES320: a project rule that is an unchanged copy of an older sample of drag-lint is named as one.</summary>
/// <remarks>Category v320rules.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V290QRule29.Allowed;

type
  /// <summary>The notice index-rule-old-copy.</summary>
  [TestFixture]
  [Category('v320rules')]
  TDLTV320OldCopyTest = class
  strict private
    FFx: TC4Fx;
    FUser: TDLOwnUserFolder;
    FDb: string;
    FRuleFile: string;
    procedure PutRule(const pRule: string);
  public
    /// <summary>An indexed unit and a user folder of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint-all and rule-check name the copy, the version and what to do; the rule still runs and no finding counts as missing.</summary>
    [Test] procedure OldQuery_IsNamed;
    /// <summary>A copy whose query the user changed and a copy of the present sample are left alone.</summary>
    /// <param name="pWhich">changed or present.</param>
    [Test]
    [TestCase('changed', 'changed')]
    [TestCase('present', 'present')]
    procedure Others_AreNot(const pWhich: string);
    /// <summary>The query of a sample is the pinned one. A new query needs the digest of the one before in FORMER_QUERIES.</summary>
    /// <param name="pId">The sample.</param>
    /// <param name="pDigest">SHA-256 of its query, white space as one blank.</param>
    [Test]
    [TestCase('members', 'own-class-member-count,6ffbf5004cc391cbcf5b65bd94276eb1211d87d598dbc993fc06da33f8819737')]
    [TestCase('data layer', 'own-form-uses-data-layer,8db531f5fbe6721f493a142b726fe37a05b74ae9812358a1531d0631039e3a5d')]
    [TestCase('query', 'own-query-outside-datamodule,9c5e1bd758af012b92650fc5380f194f29bc93a37d8e1e2cad0363d33fd90051')]
    [TestCase('caller', 'own-routine-without-caller,b3acbe6897a50043399960ecc9689f2604a4c1cc53ac0665f676fd9f268244cc')]
    [TestCase('table', 'own-sql-names-table,732eecdf2851c3644fc81e8e8d27cd164319eb4d4f4d3befe159f7dbfc6ba543')]
    procedure SampleQuery_IsPinned(const pId, pDigest: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  DLT.Paths;

const
  RULE_ID = 'own-class-member-count';
  RULE_FILE = 'src\_D-RAG\rules\' + RULE_ID + '.dlrule.json';
  { the sample as 2.9 to 2.17 had it, switched on and with another title }
  OLD_RULE = '{"id": "own-class-member-count", "title": "My big classes", "severity": "info", "category": "structure", "enabled": true,'#10 +
    '"message": "{symbol} has {members} members", "needs": { "tables": ["symbols", "files"] }, "sql": ['#10 +
    '"SELECT f.path AS file, c.start_line AS line, c.start_col AS col, c.name AS symbol, count(*) AS members",'#10 +
    '"FROM symbols c",'#10 +
    '"JOIN symbols m ON m.parent_id = c.id AND m.kind IN (''method'', ''constructor'', ''destructor'', ''field'', ''property'')",'#10 +
    '"JOIN files f ON f.id = c.file_id",'#10 +
    '"WHERE c.kind = ''class''",'#10 +
    '"GROUP BY c.id",'#10 +
    '"HAVING count(*) > 60",'#10 +
    '"ORDER BY members DESC"]}';

procedure TDLTV320OldCopyTest.Setup;
begin
  FFx:= TC4Fx.Create('v320oldcopy');
  FUser:= TDLOwnUserFolder.Create(FFx.P('user'));
  var Fields: TArray<string>:= nil;
  for var I: Integer:= 1 to 61 do Fields:= Fields + [Format('    F%d: Integer;', [I])];
  FFx.Put('src\UA.pas', 'unit UA;'#10'interface'#10'type'#10'  TBig = class'#10 + string.Join(#10, Fields) + #10'  end;'#10'implementation'#10'end.'#10);
  FDb:= FFx.P('src\_D-RAG\p.sqlite');
  FRuleFile:= FFx.P(RULE_FILE);
  ForceDirectories(ExtractFilePath(FRuleFile));
  var Ran: TC4Res:= FFx.Index(FFx.P('src'), FDb);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

procedure TDLTV320OldCopyTest.TearDown;
begin
  FreeAndNil(FUser);
  FreeAndNil(FFx);
end;

procedure TDLTV320OldCopyTest.PutRule(const pRule: string);
begin
  FFx.Put(RULE_FILE, pRule);
  var Ran: TC4Res:= FFx.Run(['rule-allow', ExtractFileDir(FRuleFile)]);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

procedure TDLTV320OldCopyTest.OldQuery_IsNamed;
begin
  PutRule(OLD_RULE);
  var Ran: TC4Res:= FFx.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', RULE_ID, '--json']);
  Assert.Contains(Ran.Out, 'TBig has 61 members');
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Ran:= FFx.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', RULE_ID]);
  Assert.Contains(Ran.Out, 'is an unchanged copy of a sample of drag-lint before 2.18');
  Assert.Contains(Ran.Out, '(rule-allow)');
  Assert.DoesNotContain(Ran.Out, 'incomplete');
  Assert.DoesNotContain(Ran.Out, 'answered in part');
  Ran:= FFx.Run(['rule-check', FRuleFile, '--db', FDb, '--json']);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, '"old_copy"');
  Ran:= FFx.Run(['rule-check', FRuleFile, '--db', FDb]);
  Assert.Contains(Ran.Out, 'is an unchanged copy');
end;

// positive-control: the rule runs and reports the class, OldQuery_IsNamed shows the sentence
procedure TDLTV320OldCopyTest.Others_AreNot(const pWhich: string);
begin
  if pWhich = 'changed' then PutRule(OLD_RULE.Replace('> 60', '> 59'))
  else PutRule(TFile.ReadAllText(TDLPaths.Repo('rules\' + RULE_ID + '.dlrule.json')).Replace('"enabled": false', '"enabled": true'));
  var Ran: TC4Res:= FFx.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', RULE_ID]);
  Assert.Contains(Ran.Out, 'TBig has 61 members');
  Assert.DoesNotContain(Ran.Out, 'unchanged copy');
end;

procedure TDLTV320OldCopyTest.SampleQuery_IsPinned(const pId, pDigest: string);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\' + pId + '.dlrule.json')));
  try
    var Lines: TArray<string>:= nil;
    for var Line: TJSONValue in Doc.GetValue<TJSONArray>('sql') do Lines:= Lines + [Line.Value];
    var Query: string:= string.Join(' ', string.Join(' ', Lines).Split([' '], TStringSplitOptions.ExcludeEmpty));
    Assert.AreEqual(pDigest, THashSHA2.GetHashString(Query), 'the query changed: add the digest of the one before to FORMER_QUERIES, then pin the new one here');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320OldCopyTest);

end.
