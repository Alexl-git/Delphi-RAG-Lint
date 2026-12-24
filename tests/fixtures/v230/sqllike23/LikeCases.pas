unit LikeCases;

{ SQLLIKE23. A line that must report carries "FIRE sql-like-leading-wildcard"; every other line is silent. }

interface

uses
  FireDAC.Comp.Client;

type
  TLikeCases = class
  private
    Q: TFDQuery;
    procedure Cases(const AName: string);
  end;

implementation

procedure TLikeCases.Cases(const AName: string);
begin
  Q.SQL.Text:= 'select A from T where B like ''%form''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%\' + AName + '.dfm''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%form'' and STATE = 1';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%form'' or ID = :ID';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%form'' and ID = :ID';
  Q.SQL.Text:= 'select A from T where ID = :ID and B like ''%form''';
  Q.SQL.Text:= 'select A from T where B like ''%form'' and T.OWNER_ID = 7';
end;

end.
