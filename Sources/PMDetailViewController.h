#import <UIKit/UIKit.h>
#import "PMModels.h"

@interface PMDetailViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
- (id)initWithArtist:(PMArtist *)artist;
- (id)initWithAlbum:(PMAlbum *)album;
@end
