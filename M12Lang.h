// M12Lang - Modern1218 dil destegi. Anahtarlar Ingilizce metindir; secili dilde ceviri yoksa Ingilizce gorunur.
#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif
NSString *M12L(NSString *key) NS_FORMAT_ARGUMENT(1);   // secili dilde ceviri (yoksa key'in kendisi = Ingilizce)
NSString *M12LangCode(void);
void M12LangReload(void);        // ayardaki dili tekrar oku ve cevirileri yukle
#ifdef __cplusplus
}
#endif
