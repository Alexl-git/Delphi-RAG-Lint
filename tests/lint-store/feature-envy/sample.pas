unit sample;

interface

type
  TFormatter = class
  public
    function Bold(const S: string): string;
    function Italic(const S: string): string;
    function Indent(const S: string): string;
    function Wrap(const S: string): string;
    function Format(const S: string): string;
    procedure Put(const S: string);
  end;

  TReport = class
  private
    FFmt: TFormatter;
    FA, FB, FC: string;
  public
    function Header(const S: string): string;
    function Footer(const S: string): string;
    function Summarize(const S: string): string;
    procedure Print;
    procedure Balanced;
    procedure Render(AFmt: TFormatter);
    procedure Describe;
    procedure Save(AWriter: TLibWriter);
    procedure Store(AFmt: TFormatter);
    procedure Load(AFmt: TFormatter);
    procedure Chain(AFmt: TFormatter);
    property Title: string read FA write FA;
  end;

implementation

function TFormatter.Bold(const S: string): string;
begin
  Result := '<b>' + S + '</b>';
end;

function TFormatter.Italic(const S: string): string;
begin
  Result := '<i>' + S + '</i>';
end;

function TFormatter.Indent(const S: string): string;
begin
  Result := '  ' + S;
end;

function TFormatter.Wrap(const S: string): string;
begin
  Result := '[' + S + ']';
end;

function TFormatter.Format(const S: string): string;
begin
  Result := S;
end;

procedure TFormatter.Put(const S: string);
begin
end;

function TReport.Header(const S: string): string;
begin
  Result := 'HEADER' + S;
end;

function TReport.Footer(const S: string): string;
begin
  Result := 'FOOTER' + S;
end;

function TReport.Summarize(const S: string): string;
begin
  Result := 'SUMMARY' + S;
end;

procedure TReport.Print;
var
  Line: string;
begin
  Line := Header(Line);
  Line := FFmt.Bold(Line);
  Line := FFmt.Italic(Line);
  Line := FFmt.Indent(Line);
  Line := FFmt.Wrap(Line);
end;

procedure TReport.Balanced;
var
  Line: string;
begin
  Line := Header(Line);
  Line := Footer(Line);
  Line := Summarize(Line);
  Line := FFmt.Bold(Line);
end;

procedure TReport.Render(AFmt: TFormatter);
var
  Line: string;
begin
  Line := Header(Line);
  Line := AFmt.Bold(Line);
  Line := AFmt.Italic(Line);
  Line := AFmt.Indent(Line);
  Line := AFmt.Wrap(Line);
  Line := AFmt.Bold(Line);
end;

procedure TReport.Describe;
var
  Line: string;
begin
  Line := Format('%s', [FA]);
  Line := Format('%s', [FB]);
  Line := Format('%s', [FC]);
  Line := Format('%s', [Line]);
end;

procedure TReport.Save(AWriter: TLibWriter);
begin
  AWriter.Put(FA);
  AWriter.Put(FB);
  AWriter.Put(FC);
  AWriter.Put(FA + FB);
end;

procedure TReport.Store(AFmt: TFormatter);
begin
  AFmt.Put(FA);
  AFmt.Put(FB);
  AFmt.Put(FC);
  AFmt.Put(FA);
end;

procedure TReport.Load(AFmt: TFormatter);
begin
  Title := AFmt.Bold('a');
  Title := AFmt.Italic('b');
  Title := AFmt.Indent('c');
  Title := AFmt.Wrap('d');
end;

procedure TReport.Chain(AFmt: TFormatter);
begin
  AFmt.Next.Bold('a');
  AFmt.Next.Italic('b');
end;

end.
