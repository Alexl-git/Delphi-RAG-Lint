unit DragLint.Plugin.RuleSubjects;
{ OPTIONS311 (2.11): readable names for the groups of the Lint rules page, and the subject of a rule inside a big group. Both are for
  the eye only: ids, categories and settings do not know them. The subject comes from the words of the rule id, so a new rule finds its
  place without an entry here. }

interface

/// <summary>The category of the catalog in readable words: "data-flow" becomes "Data flow", "ui" becomes "User interface".</summary>
/// <param name="pCategory">Category as the catalog writes it.</param>
/// <returns>The name to show; an unknown category with its first letter in upper case.</returns>
function CategoryTitle(const pCategory: string): string;

/// <summary>The subject of a rule, from the words of its id. The first subject of the table that has one of the words wins.</summary>
/// <param name="pRuleId">Id of the rule.</param>
/// <returns>Exactly one subject; OTHER_SUBJECT when no word is known.</returns>
function SubjectOf(const pRuleId: string): string;

const
  /// <summary>The subject of the rules that fit no other one; the last line of a group.</summary>
  OTHER_SUBJECT = 'Other';

implementation

uses
  System.SysUtils,
  System.StrUtils;

type
  TNamed = record
    Name : string;
    Words: string;
  end;

const
  { categories whose words alone do not read well }
  TITLES: array[0..3] of TNamed = (
    (Name: 'User interface'; Words: 'ui'),
    (Name: 'FireDAC'; Words: 'firedac'),
    (Name: 'Field repository'; Words: 'field-repo'),
    (Name: 'Visual check of forms'; Words: 'visual'));

  { The order decides: exception-escapes-thread is about threads, dfm-hardcoded-credential about credentials. }
  SUBJECTS: array[0..14] of TNamed = (
    (Name: 'Threads and locks';
     Words: 'thread threads lock locks locked unlocked locking parallel synchronize task waitfor criticalsection deadlock threadvar wait race'),
    (Name: 'Passwords and encryption';
     Words: 'password credential secret crypto cipher encryption hash salt kdf rsa csprng decrypted randomize'),
    (Name: 'Exceptions'; Words: 'exception except raise raised reraise reraises finally catch try'),
    (Name: 'SQL and data access'; Words: 'sql dataset datasource transaction query db schema table firedac null nullable delimited repo'),
    (Name: 'Web and network';
     Words: 'http https web tls ssl ssh cookie cors url html certificate route redirect ip xml deserialization ssrf mail network server ' +
       'cleartext decompress'),
    (Name: 'Unused code'; Words: 'unused dead unreachable'),
    (Name: 'Forms and user interface';
     Words: 'dfm form forms ui component vcl screen modal processmessages onchange handler message datamodule'),
    (Name: 'Files and processes';
     Words: 'file filename path folder createprocess process shellexecute loadlibrary command dll io stream pipe dacl privileged open'),
    (Name: 'Strings and text';
     Words: 'string stringlist char pchar ansi utf8 format formatsettings regex uppercase text replace pos word length homoglyph bidi'),
    (Name: 'Numbers and dates';
     Words: 'integer float math division rounding money epsilon nan overflow shift bit bitwise abs min magic number unsigned xor narrows ' +
       'widening time lossy narrow hresult random ord'),
    (Name: 'Memory and pointers';
     Words: 'memory nil address free freed leak destructor destroy dtor fillchar sizeof record overlay setlength temporary alloc'),
    (Name: 'Arrays, lists and enums'; Words: 'index indexof array dictionary collection list bounds count enum trygetvalue'),
    (Name: 'Units and dependencies'; Words: 'unit uses cycle circular dependency layering init initialization finalization global ifdef'),
    (Name: 'Classes and interfaces';
     Words: 'inherited class classname virtual override overridden interface constructor ctor abstract ancestor method property self ' +
       'equals guid cast typecast field member rtti downcast'),
    (Name: 'Conditions and loops';
     Words: 'loop for condition conditional boolean comparison if ifthen else case operand precedence compare logical true evaluation ' +
       'brackets swap recursion begin exit jumps assignment assert circuit'));

function CategoryTitle(const pCategory: string): string;
begin
  for var Known: TNamed in TITLES do
    if SameText(Known.Words, pCategory) then Exit(Known.Name);
  Result:= pCategory.Replace('-', ' ', [rfReplaceAll]);
  if Result <> '' then Result[1]:= UpCase(Result[1]);
end;

function SubjectOf(const pRuleId: string): string;
begin
  var Words: TArray<string>:= pRuleId.ToLower.Split(['-']);
  for var Subject: TNamed in SUBJECTS do
    for var Word: string in Words do
      if ContainsStr(' ' + Subject.Words + ' ', ' ' + Word + ' ') then Exit(Subject.Name);
  Result:= OTHER_SUBJECT;
end;

end.
