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
  Q.SQL.Text:= 'select A from T where B like ''%.dfm''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%\' + AName + '.dfm''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%.dfm'' and STATE = 1';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%.dfm'' or ID = :ID';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%.dfm'' and ID = :ID';
  Q.SQL.Text:= 'select A from T where ID = :ID and B like ''%.dfm''';
  Q.SQL.Text:= 'select A from T where B like ''%.dfm'' and T.OWNER_ID = 7';
end;

end.
