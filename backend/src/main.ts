import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import config from './config/config';

async function bootstrap() {
  if (!config().jwt.secret) {
    throw new Error(
      'JWT_SECRET must be configured before starting the server.',
    );
  }

  const app = await NestFactory.create(AppModule);

  app.setGlobalPrefix('api');

  const { port } = config();
  if (process.env.HOST) {
    await app.listen(port, process.env.HOST);
  } else {
    await app.listen(port);
  }
}
bootstrap();
